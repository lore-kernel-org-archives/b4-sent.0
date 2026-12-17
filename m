From: Bin Luo <luob87709@gmail.com>
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: dm-devel@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v2] dm-crypt: serialize key manipulation, table status, and
 suspend/resume
Date: Thu, 17 Dec 2026 13:02:14 +0800
Message-ID: <20261217050214.488-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797483734; l=14539;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=3o1tDggOyjwPjcKHtChz0MkybVFLJXjusWrI5etxoGA=;
 b=OCEyjHPyz9H7qSnVeMk3NDsngADSRr7i8MzTuElFejx9nVt8OpT39UosU4DFxDOdQ47Bgw4a1
 N3HVf/qxnzCCc1/vkgF3X2Ove9o31ciWjLQuA7AMx79sS6yQNC6/imu
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

Device-mapper delivers DM_TARGET_MSG (target_message()) and
DM_TABLE_STATUS (table_status()) under the live table's SRCU read lock
without mutual exclusion.  In dm-crypt, crypt_message() invokes
crypt_set_key() and crypt_wipe_key() without synchronization, which
free and replace cc->key_string via kfree_sensitive(), overwrite cc->key
and cipher tfm keys, and toggle DM_CRYPT_KEY_VALID.  Meanwhile,
crypt_status(STATUSTYPE_TABLE) reads cc->key_string and cc->key locklessly,
and crypt_postsuspend()/crypt_preresume()/crypt_resume() inspect or toggle
DM_CRYPT_SUSPENDED and DM_CRYPT_KEY_VALID without serialization.

Concurrent DM_TARGET_MSG ("key set" / "key wipe") and DM_TABLE_STATUS
ioctls on a suspended dm-crypt target therefore race on cc->key_string
and cc->key, triggering a slab-use-after-free / double-free:

  BUG: KASAN: slab-use-after-free in kfree_sensitive+0xe/0x50
  Read of size 1 at addr ffff88800d936380 by task dmcrypt_key_rac/100
  Call Trace:
   ksize+0x1c/0x130
   kfree_sensitive+0xe/0x50
   crypt_message+0x1e0/0x520
   target_message+0x4fc/0x6a0
   ctl_ioctl+0x362/0xa10
  Allocated by task 98:
   kstrdup+0x35/0x90
   crypt_set_key+0x2ba/0x640
   crypt_message+0x30e/0x520
  Freed by task 99:
   kfree+0x303/0x530
   crypt_message+0x1e0/0x520

Add a per-target mutex (cc->key_lock), initialized before the first error
path in crypt_ctr() and destroyed in crypt_dtr(), to serialize key
manipulation in crypt_message(), key/key_string formatting in
crypt_status(STATUSTYPE_TABLE), and suspend/resume flag transitions.

To avoid deadlocking with dm_resume() or crypt_status() during memory
reclaim or key construction, perform keyring key lookup and GFP_NOIO
allocations before acquiring cc->key_lock, and wrap the locked key
installation and wipe sections with memalloc_noio_save()/restore().
Clear DM_CRYPT_SUSPENDED atomically inside crypt_preresume() under
cc->key_lock once DM_CRYPT_KEY_VALID is verified so a concurrent
"key wipe" cannot race between preresume and live I/O resumption.

Fixes: c538f6ec9f56 ("dm crypt: add ability to use keys from the kernel key retention service")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Move keyring lookup (request_key(), down_read(&key->sem)) and GFP_NOIO
  allocations outside cc->key_lock, and guard locked key installation/wipe
  with memalloc_noio_save()/restore() to avoid reclaim and key-helper
  deadlocks with dm_resume() and crypt_status() (Sashiko AI review).
- Clear DM_CRYPT_SUSPENDED atomically in crypt_preresume() under
  cc->key_lock after validating DM_CRYPT_KEY_VALID (removing the separate
  crypt_resume() gap) to close the TOCTOU window against concurrent
  "key wipe" (Sashiko AI review).
---
 drivers/md/dm-crypt.c | 228 ++++++++++++++++++++++++++++++++++--------
 1 file changed, 184 insertions(+), 44 deletions(-)

diff --git a/drivers/md/dm-crypt.c b/drivers/md/dm-crypt.c
index 02038a9..75a0282 100644
--- a/drivers/md/dm-crypt.c
+++ b/drivers/md/dm-crypt.c
@@ -20,6 +20,7 @@
 #include <linux/blk-integrity.h>
 #include <linux/crc32.h>
 #include <linux/mempool.h>
+#include <linux/sched/mm.h>
 #include <linux/slab.h>
 #include <linux/crypto.h>
 #include <linux/fips.h>
@@ -232,6 +233,7 @@ struct crypt_config {
 
 	struct bio_set bs;
 	struct mutex bio_alloc_lock;
+	struct mutex key_lock; /* serializes key ops, status, suspend/resume */
 
 	u8 *authenc_key; /* space for keys in authenc() format (if used) */
 	u8 key[] __counted_by(key_size);
@@ -2452,7 +2454,7 @@ static bool contains_whitespace(const char *str)
 	return false;
 }
 
-static int set_key_user(struct crypt_config *cc, struct key *key)
+static int set_key_user(u8 *key_buf, unsigned int key_size, struct key *key)
 {
 	const struct user_key_payload *ukp;
 
@@ -2460,15 +2462,17 @@ static int set_key_user(struct crypt_config *cc, struct key *key)
 	if (!ukp)
 		return -EKEYREVOKED;
 
-	if (cc->key_size != ukp->datalen)
+	if (key_size != ukp->datalen)
 		return -EINVAL;
 
-	memcpy(cc->key, ukp->data, cc->key_size);
+	if (key_size)
+		memcpy(key_buf, ukp->data, key_size);
 
 	return 0;
 }
 
-static int set_key_encrypted(struct crypt_config *cc, struct key *key)
+static int set_key_encrypted(u8 *key_buf, unsigned int key_size,
+			     struct key *key)
 {
 	const struct encrypted_key_payload *ekp;
 
@@ -2476,15 +2480,16 @@ static int set_key_encrypted(struct crypt_config *cc, struct key *key)
 	if (!ekp)
 		return -EKEYREVOKED;
 
-	if (cc->key_size != ekp->decrypted_datalen)
+	if (key_size != ekp->decrypted_datalen)
 		return -EINVAL;
 
-	memcpy(cc->key, ekp->decrypted_data, cc->key_size);
+	if (key_size)
+		memcpy(key_buf, ekp->decrypted_data, key_size);
 
 	return 0;
 }
 
-static int set_key_trusted(struct crypt_config *cc, struct key *key)
+static int set_key_trusted(u8 *key_buf, unsigned int key_size, struct key *key)
 {
 	const struct trusted_key_payload *tkp;
 
@@ -2492,21 +2497,24 @@ static int set_key_trusted(struct crypt_config *cc, struct key *key)
 	if (!tkp)
 		return -EKEYREVOKED;
 
-	if (cc->key_size != tkp->key_len)
+	if (key_size != tkp->key_len)
 		return -EINVAL;
 
-	memcpy(cc->key, tkp->key, cc->key_size);
+	if (key_size)
+		memcpy(key_buf, tkp->key, key_size);
 
 	return 0;
 }
 
-static int crypt_set_keyring_key(struct crypt_config *cc, const char *key_string)
+static int crypt_get_keyring_key(struct crypt_config *cc,
+				 const char *key_string, u8 *key_buf,
+				 char **new_key_string)
 {
-	char *new_key_string, *key_desc;
+	char *ks, *key_desc;
 	int ret;
 	struct key_type *type;
 	struct key *key;
-	int (*set_key)(struct crypt_config *cc, struct key *key);
+	int (*set_key)(u8 *key_buf, unsigned int key_size, struct key *key);
 
 	/*
 	 * Reject key_string with whitespace. dm core currently lacks code for
@@ -2540,37 +2548,63 @@ static int crypt_set_keyring_key(struct crypt_config *cc, const char *key_string
 		return -EINVAL;
 	}
 
-	new_key_string = kstrdup(key_string, GFP_KERNEL);
-	if (!new_key_string)
+	ks = kstrdup(key_string, GFP_NOIO);
+	if (!ks)
 		return -ENOMEM;
 
 	key = request_key(type, key_desc + 1, NULL);
 	if (IS_ERR(key)) {
 		ret = PTR_ERR(key);
-		goto free_new_key_string;
+		goto free_ks;
 	}
 
 	down_read(&key->sem);
-	ret = set_key(cc, key);
+	ret = set_key(key_buf, cc->key_size, key);
 	up_read(&key->sem);
 	key_put(key);
 	if (ret < 0)
-		goto free_new_key_string;
+		goto free_ks;
+
+	*new_key_string = ks;
+	return 0;
+
+free_ks:
+	kfree_sensitive(ks);
+	return ret;
+}
+
+static int crypt_set_keyring_key(struct crypt_config *cc, const char *key_string)
+{
+	char *new_key_string = NULL;
+	u8 *key_buf = NULL;
+	int ret;
+
+	if (cc->key_size) {
+		key_buf = kmalloc(cc->key_size, GFP_NOIO);
+		if (!key_buf)
+			return -ENOMEM;
+	}
+
+	ret = crypt_get_keyring_key(cc, key_string, key_buf, &new_key_string);
+	if (ret)
+		goto out;
 
 	/* clear the flag since following operations may invalidate previously valid key */
 	clear_bit(DM_CRYPT_KEY_VALID, &cc->flags);
+	if (cc->key_size)
+		memcpy(cc->key, key_buf, cc->key_size);
 
 	ret = crypt_setkey(cc);
 	if (ret)
-		goto free_new_key_string;
+		goto out;
 
 	set_bit(DM_CRYPT_KEY_VALID, &cc->flags);
 	kfree_sensitive(cc->key_string);
 	cc->key_string = new_key_string;
-	return 0;
-
-free_new_key_string:
+	new_key_string = NULL;
+out:
 	kfree_sensitive(new_key_string);
+	kfree_sensitive(key_buf);
 	return ret;
 }
 
@@ -2599,6 +2633,13 @@ static int get_key_size(char **key_string)
 
 #else
 
+static int crypt_get_keyring_key(struct crypt_config *cc,
+				 const char *key_string, u8 *key_buf,
+				 char **new_key_string)
+{
+	return -EINVAL;
+}
+
 static int crypt_set_keyring_key(struct crypt_config *cc, const char *key_string)
 {
 	return -EINVAL;
@@ -2755,6 +2796,7 @@ static void crypt_dtr(struct dm_target *ti)
 	kfree_sensitive(cc->authenc_key);
 
 	mutex_destroy(&cc->bio_alloc_lock);
+	mutex_destroy(&cc->key_lock);
 
 	/* Must zero key material before freeing */
 	kfree_sensitive(cc);
@@ -3241,6 +3283,8 @@ static int crypt_ctr(struct dm_target *ti, unsigned int argc, char **argv)
 		return ret;
 	}
 
+	mutex_init(&cc->key_lock);
+
 	cc->key_size = key_size;
 	cc->sector_size = (1 << SECTOR_SHIFT);
 	cc->sector_shift = 0;
@@ -3548,6 +3592,7 @@ static void crypt_status(struct dm_target *ti, status_type_t type,
 	case STATUSTYPE_TABLE:
 		DMEMIT("%s ", cc->cipher_string);
 
+		mutex_lock(&cc->key_lock);
 		if (cc->key_size > 0) {
 			if (cc->key_string)
 				DMEMIT(":%u:%s", cc->key_size, cc->key_string);
@@ -3559,6 +3604,7 @@ static void crypt_status(struct dm_target *ti, status_type_t type,
 			}
 		} else
 			DMEMIT("-");
+		mutex_unlock(&cc->key_lock);
 
 		DMEMIT(" %llu %s %llu", (unsigned long long)cc->iv_offset,
 				cc->dev->name, (unsigned long long)cc->start);
@@ -3633,26 +3679,124 @@ static void crypt_postsuspend(struct dm_target *ti)
 {
 	struct crypt_config *cc = ti->private;
 
+	mutex_lock(&cc->key_lock);
 	set_bit(DM_CRYPT_SUSPENDED, &cc->flags);
+	mutex_unlock(&cc->key_lock);
 }
 
 static int crypt_preresume(struct dm_target *ti)
 {
 	struct crypt_config *cc = ti->private;
+	int ret = 0;
 
+	mutex_lock(&cc->key_lock);
 	if (!test_bit(DM_CRYPT_KEY_VALID, &cc->flags)) {
 		DMERR("aborting resume - crypt key is not set.");
-		return -EAGAIN;
+		ret = -EAGAIN;
+	} else {
+		/*
+		 * Atomically close the key-manipulation window once the key
+		 * has been verified so a concurrent "key wipe" cannot race
+		 * between preresume and live I/O resumption.
+		 */
+		clear_bit(DM_CRYPT_SUSPENDED, &cc->flags);
 	}
+	mutex_unlock(&cc->key_lock);
 
-	return 0;
+	return ret;
 }
 
-static void crypt_resume(struct dm_target *ti)
+static int crypt_message_set_key(struct crypt_config *cc, char *key)
 {
-	struct crypt_config *cc = ti->private;
+	char *new_key_string = NULL;
+	u8 *key_buf = NULL;
+	size_t key_string_len;
+	unsigned int noio_flag;
+	int key_size, ret;
+
+	/* The key size may not be changed. */
+	key_size = get_key_size(&key);
+	key_string_len = strlen(key);
+	if (key_size < 0 || cc->key_size != key_size) {
+		memzero_explicit(key, key_string_len);
+		return -EINVAL;
+	}
 
-	clear_bit(DM_CRYPT_SUSPENDED, &cc->flags);
+	if (!cc->key_size && strcmp(key, "-")) {
+		memzero_explicit(key, key_string_len);
+		return -EINVAL;
+	}
+
+	if (cc->key_size) {
+		key_buf = kmalloc(cc->key_size, GFP_NOIO);
+		if (!key_buf) {
+			memzero_explicit(key, key_string_len);
+			return -ENOMEM;
+		}
+	}
+
+	/*
+	 * Perform keyring lookup and allocations outside cc->key_lock so
+	 * waiting on key construction or memory reclaim cannot deadlock
+	 * against crypt_status() or dm_resume().
+	 */
+	if (key[0] == ':') {
+		ret = crypt_get_keyring_key(cc, key + 1, key_buf,
+					    &new_key_string);
+		memzero_explicit(key, key_string_len);
+		if (ret)
+			goto out_free;
+	} else {
+		if (cc->key_size &&
+		    (key_string_len != cc->key_size * 2 ||
+		     hex2bin(key_buf, key, cc->key_size) < 0)) {
+			memzero_explicit(key, key_string_len);
+			ret = -EINVAL;
+			goto out_free;
+		}
+		memzero_explicit(key, key_string_len);
+	}
+
+	noio_flag = memalloc_noio_save();
+	mutex_lock(&cc->key_lock);
+	if (!test_bit(DM_CRYPT_SUSPENDED, &cc->flags)) {
+		mutex_unlock(&cc->key_lock);
+		memalloc_noio_restore(noio_flag);
+		DMWARN("not suspended during key manipulation.");
+		ret = -EINVAL;
+		goto out_free;
+	}
+
+	clear_bit(DM_CRYPT_KEY_VALID, &cc->flags);
+	if (!new_key_string) {
+		kfree_sensitive(cc->key_string);
+		cc->key_string = NULL;
+	}
+	if (cc->key_size)
+		memcpy(cc->key, key_buf, cc->key_size);
+
+	ret = crypt_setkey(cc);
+	if (!ret) {
+		set_bit(DM_CRYPT_KEY_VALID, &cc->flags);
+		if (new_key_string) {
+			kfree_sensitive(cc->key_string);
+			cc->key_string = new_key_string;
+			new_key_string = NULL;
+		}
+		if (cc->iv_gen_ops && cc->iv_gen_ops->init)
+			ret = cc->iv_gen_ops->init(cc);
+	}
+	/* wipe the kernel key payload copy */
+	if (cc->key_string || new_key_string)
+		memzero_explicit(cc->key, cc->key_size);
+
+	mutex_unlock(&cc->key_lock);
+	memalloc_noio_restore(noio_flag);
+
+out_free:
+	kfree_sensitive(new_key_string);
+	kfree_sensitive(key_buf);
+	return ret;
 }
 
 /* Message interface
@@ -3663,7 +3807,8 @@ static int crypt_message(struct dm_target *ti, unsigned int argc, char **argv,
 			 char *result, unsigned int maxlen)
 {
 	struct crypt_config *cc = ti->private;
-	int key_size, ret = -EINVAL;
+	unsigned int noio_flag;
+	int ret = -EINVAL;
 
 	if (argc < 2)
 		goto error;
@@ -3673,26 +3818,22 @@ static int crypt_message(struct dm_target *ti, unsigned int argc, char **argv,
 			DMWARN("not suspended during key manipulation.");
 			return -EINVAL;
 		}
-		if (argc == 3 && !strcasecmp(argv[1], "set")) {
-			/* The key size may not be changed. */
-			key_size = get_key_size(&argv[2]);
-			if (key_size < 0 || cc->key_size != key_size) {
-				memzero_explicit(argv[2], strlen(argv[2]));
+		if (argc == 3 && !strcasecmp(argv[1], "set"))
+			return crypt_message_set_key(cc, argv[2]);
+		if (argc == 2 && !strcasecmp(argv[1], "wipe")) {
+			noio_flag = memalloc_noio_save();
+			mutex_lock(&cc->key_lock);
+			if (!test_bit(DM_CRYPT_SUSPENDED, &cc->flags)) {
+				mutex_unlock(&cc->key_lock);
+				memalloc_noio_restore(noio_flag);
+				DMWARN("not suspended during key manipulation.");
 				return -EINVAL;
 			}
-
-			ret = crypt_set_key(cc, argv[2]);
-			if (ret)
-				return ret;
-			if (cc->iv_gen_ops && cc->iv_gen_ops->init)
-				ret = cc->iv_gen_ops->init(cc);
-			/* wipe the kernel key payload copy */
-			if (cc->key_string)
-				memzero_explicit(cc->key, cc->key_size);
+			ret = crypt_wipe_key(cc);
+			mutex_unlock(&cc->key_lock);
+			memalloc_noio_restore(noio_flag);
 			return ret;
 		}
-		if (argc == 2 && !strcasecmp(argv[1], "wipe"))
-			return crypt_wipe_key(cc);
 	}
 
 error:
@@ -3744,7 +3885,6 @@ static struct target_type crypt_target = {
 	.status = crypt_status,
 	.postsuspend = crypt_postsuspend,
 	.preresume = crypt_preresume,
-	.resume = crypt_resume,
 	.message = crypt_message,
 	.iterate_devices = crypt_iterate_devices,
 	.io_hints = crypt_io_hints,
-- 
2.43.0


