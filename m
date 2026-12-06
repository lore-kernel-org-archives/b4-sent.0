From: Kevin Nguyen <kevinnguyen4221@gmail.com>
Date: Sat, 05 Dec 2026 18:35:10 -0600
Subject: [PATCH v2] libvhost-user: fail SET_LOG_BASE if mmap() of the log
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-libvhost-user-log-mmap-v2-1-fbac761bf1f4@gmail.com>
X-B4-Tracking: v=1; b=H4sIAL2tFGsC/3WNQQ6CMBBFr0K6dgwzIiSuvIdhUUoLYyglLTQaw
 t0tGJcuX/L/e6sI2rMO4patwuvIgd2YgE6ZUL0cOw3cJhaUU4lICAM3sXdhhiU9YXAdWCsnKA0
 V5moUStmIdJ68Nvw6xI/6y2FpnlrNu21f9Bxm599HOeK++0XoXyQiIBRKmbyqLgWV7b2zkoezc
 lbU27Z9AIXlVezOAAAA
X-Change-ID: 20261121-libvhost-user-log-mmap-6f24f5fc1aab
To: qemu-devel@nongnu.org
Cc: "Michael S. Tsirkin" <mst@redhat.com>, 
 Stefano Garzarella <sgarzare@redhat.com>, vhost-user@lists.linux.dev, 
 qemu-stable@nongnu.org, Kevin Nguyen <kevinnguyen4221@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796517316; l=2235;
 i=kevinnguyen4221@gmail.com; s=20261122; h=from:subject:message-id;
 bh=zJMwjsVXwsptav4RlLlKIZnMW66oGWYu5L+hREpchmM=;
 b=r2GaxXoKRUHVfee5fNqr2cxwnvD4sr3yEKZe/0aqnBW0oO2X2AjhP7r7J8KNJ7yQBbWtT0Ew+
 lawi1vPlV29DPGOGI0tpd3jSIKFYvSWdqkv56O1CWGrNlPRbiIK3Mb1
X-Developer-Key: i=kevinnguyen4221@gmail.com; a=ed25519;
 pk=cBY2wqCM3aigaylJj7NwKyb/YiW+LT6+Ane7Mxc7p0s=
X-Endpoint-Received: by B4 Relay for kevinnguyen4221@gmail.com/20261122 with auth_id=1599
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If mmap() of the dirty log fd fails, vu_set_log_base_exec() only
prints an error, then unmaps the previous log, stores MAP_FAILED in
dev->log_table and replies as if the request succeeded. The next
request completed with VHOST_F_LOG_ALL set writes through
(uint8_t *)-1 and the backend crashes with SIGSEGV.

Leave the existing log untouched and call vu_panic() instead, without
sending a reply. Setting log_table to NULL would avoid the crash but
silently stop dirty logging, so a migration could complete with
missing pages. The SET_LOG_BASE reply has no status field, so dropping
the connection is the only way to tell the frontend that logging
failed.

Fixes: 7b2e5c65f42f ("contrib: add libvhost-user")
Reported-by: Yuho Choi <oss.patchbox@gmail.com>A
Cc: qemu-stable@nongnu.org
Resolves: https://gitlab.com/qemu-project/qemu/-/issues/4793
Signed-off-by: Kevin Nguyen <kevinnguyen4221@gmail.com>
---
Changes in v2:
- Add Fixes to tag and Cc qemu-stable (Stefano)
- Drop err variable, close fd after the MAP_FAILED check instead
  (Stefano)

To: qemu-devel@nongnu.org
Cc: "Michael S. Tsirkin" <mst@redhat.com>
Cc: Stefano Garzarella <sgarzare@redhat.com>
Cc: vhost-user@lists.linux.dev
---
 subprojects/libvhost-user/libvhost-user.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/subprojects/libvhost-user/libvhost-user.c b/subprojects/libvhost-user/libvhost-user.c
index df21581033..8a5ac2ff44 100644
--- a/subprojects/libvhost-user/libvhost-user.c
+++ b/subprojects/libvhost-user/libvhost-user.c
@@ -1174,10 +1174,12 @@ vu_set_log_base_exec(VuDev *dev, VhostUserMsg *vmsg)
 
     rc = mmap(0, log_mmap_size, PROT_READ | PROT_WRITE, MAP_SHARED, fd,
               log_mmap_offset);
-    close(fd);
     if (rc == MAP_FAILED) {
-        perror("log mmap error");
+        vu_panic(dev, "log mmap error: %s", strerror(errno));
+        close(fd);
+        return false;
     }
+    close(fd);
 
     if (dev->log_table) {
         munmap(dev->log_table, dev->log_size);

---
base-commit: 8f66cb79044c370e3813c56ceb7a75a5ca2d0a0e
change-id: 20261121-libvhost-user-log-mmap-6f24f5fc1aab

Best regards,
--  
Kevin Nguyen <kevinnguyen4221@gmail.com>

