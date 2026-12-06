From: Aleksandar Ovcharov <aleksandarovcharovcorpo@gmail.com>
Date: Sun, 06 Dec 2026 22:43:22 +0200
Subject: [PATCH] staging: most: video: add comments for lock definitions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-staging-cleanup-v1-1-2461396736b2@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBBA0avIrDWhQspVxKKtUSNS0kEk4u6K5
 Vv8fwFjIGRokgsCHsS0+Ig8TcCO2jsU1EeDzGSVy6wSvGlH3gk7o/b7KlDpwtS1KaVSEKs14ED
 nd2y737ybCe32buC+H8JJrbJzAAAA
X-Change-ID: 20261206-staging-cleanup-e8a3b99b5288
To: Parthiban Veerasooran <parthiban.veerasooran@microchip.com>, 
 Christian Gromm <christian.gromm@microchip.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-staging@lists.linux.dev, 
 Aleksandar Ovcharov <aleksandarovcharovcorpo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796589805; l=1342;
 i=aleksandarovcharovcorpo@gmail.com; s=20261206; h=from:subject:message-id;
 bh=XJoK1dfi9RrwrBtdNoBxXQlYbYiVy90gqNrCqJ00y8o=;
 b=PgMosmifzH/vINHQOvp2hLBygJJV5cLBNhJVAtxcfDNmDrUJWnJ4UQthkOFbGVHcVem7maC7G
 bkcGa9FmFfjBz4phNLA8ofLe27RDVi8170ELDpPYfXkExfvPkk7URhW
X-Developer-Key: i=aleksandarovcharovcorpo@gmail.com; a=ed25519;
 pk=fZh4C9I1JWYP5rT4JmvRNmiF0V8rjuEgvK0EJKRsRBI=
X-Endpoint-Received: by B4 Relay for aleksandarovcharovcorpo@gmail.com/20261206 with auth_id=1771
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document what the spinlock and the mutex in struct most_video_dev
protect, as reported by checkpatch.pl --strict. No functional change.

Signed-off-by: Aleksandar Ovcharov <aleksandarovcharovcorpo@gmail.com>
---
Add comments describing what list_lock and lock protect in
struct most_video_dev, as flagged by checkpatch.pl --strict.
No functional change. Build-tested only (W=1, x86_64 defconfig
with MOST_VIDEO enabled), no hardware available.
---
 drivers/staging/most/video/video.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/staging/most/video/video.c b/drivers/staging/most/video/video.c
index 3a0445ff6..f89e22e10 100644
--- a/drivers/staging/most/video/video.c
+++ b/drivers/staging/most/video/video.c
@@ -33,6 +33,7 @@ struct most_video_dev {
 	bool mute;
 
 	struct list_head pending_mbos;
+	/* protects pending_mbos and mute */
 	spinlock_t list_lock;
 
 	struct v4l2_device v4l2_dev;
@@ -40,6 +41,7 @@ struct most_video_dev {
 	struct video_device *vdev;
 	unsigned int ctrl_input;
 
+	/* serializes V4L2 ioctls (video_device.lock) */
 	struct mutex lock;
 
 	wait_queue_head_t wait_data;

---
base-commit: 75ac49dbd67ae4054bc6e9ec7174b1fa9f0372b2
change-id: 20261206-staging-cleanup-e8a3b99b5288

Best regards,
--  
Aleksandar Ovcharov <aleksandarovcharovcorpo@gmail.com>

