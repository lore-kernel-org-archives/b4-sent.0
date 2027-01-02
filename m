From: Xiubo Li <xiubo.li@clyso.com>
Date: Sat, 02 Jan 2027 02:06:38 +0100
Subject: [PATCH] ceph: don't decrypt a sync read that found no object
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-ceph-fscrypt-sync-read-enoent-v1-1-652d87bf2c8f@clyso.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBAF0KuQWTtJ26RivIpxUYaP1EVpOpVIC
 He36vJt3k6KEqF07XYqWKPGJTXYU0cyh/QAx7GZnHG9scaxIM88qZQtV9YtCReEkZEWpMre4zJ
 4K33wZ2pHLpji+/ff7n/ra3hC6jel4/gAMHr7F4EAAAA=
X-Change-ID: 20270102-ceph-fscrypt-sync-read-enoent-55e8b51c7a56
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798852002; l=3098;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=cFPgT2a5IOvlLWmSaOy9aiXuxGwwuirod5WaViPBog0=;
 b=9oyBBpbdmJJ5okpe5gk9kdixaNfhI/EyW4cRaRkZruLmiyQ/xaCu1AeiRgBN4kX5pN680n/5+
 kg1SqQNvOPjAheETme8uc4lq58jQozjaW5TdFDtuJuFQKAq6B/Vma38
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__ceph_sync_read() of an encrypted inode allocates the extent map of the
sparse read with kmalloc() and sets sparse_ext_cnt to the number of
entries allocated; the reply then fills in both.  If the object does not
exist, the OSD returns -ENOENT and no map.  The error is turned into a
read of 0 bytes, but the pages still go to
ceph_fscrypt_decrypt_extents(), with the uninitialised map.

With init_on_alloc the entry is zero and nothing happens.  Without it the
offset and length are whatever was in the slab: mostly the read fails
with -EIO ("bad encrypted sparse extent"), and if both look aligned,
pages far outside of the page array are decrypted:

  Oops: general protection fault, probably for non-canonical address
  RIP: 0010:aes_xts_decrypt_aesni_avx+0x71/0x380
   fscrypt_decrypt_block_inplace+0x38/0x50
   ceph_fscrypt_decrypt_pages+0x8d/0xe0 [ceph]
   ceph_fscrypt_decrypt_extents+0x179/0x2a0 [ceph]
   __ceph_sync_read+0x764/0x930 [ceph]
   fill_fscrypt_truncate.constprop.0+0x20a/0x540 [ceph]
   __ceph_setattr+0x4bb/0x1130 [ceph]

The decryption used to be skipped unless ret > 0.  The commit below
dropped that check when it made errors bail out earlier, but a missing
object gets here with ret == 0.  Only decrypt if there is data, as before.

Tested on testing with a script that, in a directory of a
test_dummy_encryption mount, truncates a sparse file to a size within a
hole and then reads that hole and the data before it with sync reads,
while a second mount has the file open for writing.  One run of 25 s each,
init_on_alloc=0:

                       without this patch       with it
  release kernel
    truncates failed   5094 of 5094 (EIO)       0 of 2256
    reads failed       10188 of 20376 (EIO)     0 of 9024
  KASAN kernel         use-after-free in        0 of 141 truncates,
                       decrypt_pages(), Oops    0 of 564 reads failed

fsx in such a directory fails with -EIO in a truncate without this patch
and completes its 3000 operations with it.

Fixes: 9abee475803f ("ceph: improve error handling and short/overflow-read logic in __ceph_sync_read()")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
A sync read of an encrypted file decrypts with an uninitialised extent map
if the object does not exist.  That mostly fails with -EIO, and sometimes
crashes the kernel.
---
 fs/ceph/file.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index 09993acee60a..1e26f2422c58 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -1289,7 +1289,8 @@ ssize_t __ceph_sync_read(struct inode *inode, loff_t *ki_pos,
 			break;
 		}
 
-		if (IS_ENCRYPTED(inode)) {
+		/* on -ENOENT the extent map was never filled in */
+		if (IS_ENCRYPTED(inode) && ret > 0) {
 			int fret;
 
 			fret = ceph_fscrypt_decrypt_extents(inode, pages,

---
base-commit: 5f079b892c317c89c2dbc0d0135e55b33d11a9dc
change-id: 20270102-ceph-fscrypt-sync-read-enoent-55e8b51c7a56

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

