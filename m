From: Bin Luo <luob87709@gmail.com>
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: dm-devel@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] dm-crypt: serialize key manipulation, table status, and
 suspend/resume
Date: Thu, 17 Dec 2026 11:55:32 +0800
Message-ID: <20261217035532.382-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797479732; l=5665;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=Sd5s9AEFRC1x9r0uKjmDHnEw4cAdhF7HCL5WuFt5quk=;
 b=ShN/8ERAvfqr/Dh1L9Bt2liJiVGCBLmyv9WRgjMdMdH8TXbOwPcbQSYqvBPbkwBhC5VxpUaQT
 TAuF4WuVv5qA1pK+bhc5M4VYsvRjSr2IUIlrLmPxa95Pqp68LlpJb16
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
crypt_status(STATUSTYPE_TABLE), and state transitions in
crypt_postsuspend(), crypt_preresume(), and crypt_resume().

Fixes: c538f6ec9f56 ("dm crypt: add ability to use keys from the kernel key retention service")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/md/dm-crypt.c | 33 ++++++++++++++++++++++++++++-----
 1 file changed, 28 insertions(+), 5 deletions(-)

diff --git a/drivers/md/dm-crypt.c b/drivers/md/dm-crypt.c
index 02038a9..237c9e3 100644
--- a/drivers/md/dm-crypt.c
+++ b/drivers/md/dm-crypt.c
@@ -232,6 +232,7 @@ struct crypt_config {
 
 	struct bio_set bs;
 	struct mutex bio_alloc_lock;
+	struct mutex key_lock; /* serializes key ops, status, suspend/resume */
 
 	u8 *authenc_key; /* space for keys in authenc() format (if used) */
 	u8 key[] __counted_by(key_size);
@@ -2755,6 +2756,7 @@ static void crypt_dtr(struct dm_target *ti)
 	kfree_sensitive(cc->authenc_key);
 
 	mutex_destroy(&cc->bio_alloc_lock);
+	mutex_destroy(&cc->key_lock);
 
 	/* Must zero key material before freeing */
 	kfree_sensitive(cc);
@@ -3241,6 +3243,8 @@ static int crypt_ctr(struct dm_target *ti, unsigned int argc, char **argv)
 		return ret;
 	}
 
+	mutex_init(&cc->key_lock);
+
 	cc->key_size = key_size;
 	cc->sector_size = (1 << SECTOR_SHIFT);
 	cc->sector_shift = 0;
@@ -3548,6 +3552,7 @@ static void crypt_status(struct dm_target *ti, status_type_t type,
 	case STATUSTYPE_TABLE:
 		DMEMIT("%s ", cc->cipher_string);
 
+		mutex_lock(&cc->key_lock);
 		if (cc->key_size > 0) {
 			if (cc->key_string)
 				DMEMIT(":%u:%s", cc->key_size, cc->key_string);
@@ -3559,6 +3564,7 @@ static void crypt_status(struct dm_target *ti, status_type_t type,
 			}
 		} else
 			DMEMIT("-");
+		mutex_unlock(&cc->key_lock);
 
 		DMEMIT(" %llu %s %llu", (unsigned long long)cc->iv_offset,
 				cc->dev->name, (unsigned long long)cc->start);
@@ -3633,26 +3639,33 @@ static void crypt_postsuspend(struct dm_target *ti)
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
 	}
+	mutex_unlock(&cc->key_lock);
 
-	return 0;
+	return ret;
 }
 
 static void crypt_resume(struct dm_target *ti)
 {
 	struct crypt_config *cc = ti->private;
 
+	mutex_lock(&cc->key_lock);
 	clear_bit(DM_CRYPT_SUSPENDED, &cc->flags);
+	mutex_unlock(&cc->key_lock);
 }
 
 /* Message interface
@@ -3669,7 +3682,9 @@ static int crypt_message(struct dm_target *ti, unsigned int argc, char **argv,
 		goto error;
 
 	if (!strcasecmp(argv[0], "key")) {
+		mutex_lock(&cc->key_lock);
 		if (!test_bit(DM_CRYPT_SUSPENDED, &cc->flags)) {
+			mutex_unlock(&cc->key_lock);
 			DMWARN("not suspended during key manipulation.");
 			return -EINVAL;
 		}
@@ -3677,22 +3692,30 @@ static int crypt_message(struct dm_target *ti, unsigned int argc, char **argv,
 			/* The key size may not be changed. */
 			key_size = get_key_size(&argv[2]);
 			if (key_size < 0 || cc->key_size != key_size) {
+				mutex_unlock(&cc->key_lock);
 				memzero_explicit(argv[2], strlen(argv[2]));
 				return -EINVAL;
 			}
 
 			ret = crypt_set_key(cc, argv[2]);
-			if (ret)
+			if (ret) {
+				mutex_unlock(&cc->key_lock);
 				return ret;
+			}
 			if (cc->iv_gen_ops && cc->iv_gen_ops->init)
 				ret = cc->iv_gen_ops->init(cc);
 			/* wipe the kernel key payload copy */
 			if (cc->key_string)
 				memzero_explicit(cc->key, cc->key_size);
+			mutex_unlock(&cc->key_lock);
+			return ret;
+		}
+		if (argc == 2 && !strcasecmp(argv[1], "wipe")) {
+			ret = crypt_wipe_key(cc);
+			mutex_unlock(&cc->key_lock);
 			return ret;
 		}
-		if (argc == 2 && !strcasecmp(argv[1], "wipe"))
-			return crypt_wipe_key(cc);
+		mutex_unlock(&cc->key_lock);
 	}
 
 error:
-- 
2.43.0


