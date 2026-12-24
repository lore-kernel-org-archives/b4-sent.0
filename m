Subject: [PATCH] vdpa_sim: serialize vdpasim_set_vq_cb() with dataplane
 worker
From: Bin Luo <luob87709@gmail.com>
To: "Michael S. Tsirkin" <mst@redhat.com>, 
 Jason Wang <jasowangio@gmail.com>, 
 =?utf-8?q?Eugenio_P=C3=A9rez?= <eperezma@redhat.com>
Cc: Xuan Zhuo <xuanzhuo@linux.alibaba.com>, 
 Stefano Garzarella <sgarzare@redhat.com>, virtualization@lists.linux.dev, 
 linux-kernel@vger.kernel.org
Date: Thu, 24 Dec 2026 08:19:41 +0000
Message-Id: <20261224081941.162708-1-luob87709@gmail.com>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798100381; l=1723;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=AZ4ezoEE8xTeUihhasQz1RbgYiZMcx5j6YNpg8Xocqc=;
 b=MhOxjC/+7RksBwukl7rZ4cFihVP2pfDZHrA7Tm05aHtJqS7uFGJr23mS5eSMOfKQNVqI4+bMu
 dUgFkYZwO/9CCulrWjUrEcw9tr3Q80JDfp/ChBiIZwI9YOyld79OJ/y
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vdpasim_set_vq_cb() updates vq->cb and vq->private without holding
vdpasim->mutex, while the dataplane workers (vdpasim_blk_work(),
vdpasim_net_work(), and vdpasim_handle_cvq()) read and invoke them
under vdpasim->mutex.

When vhost-vdpa handles VHOST_SET_VRING_CALL while traffic is running,
it clears the callback via ops->set_vq_cb() before dropping the old
eventfd_ctx in vhost_vring_ioctl(), and later installs the new callback.
Without taking vdpasim->mutex in vdpasim_set_vq_cb(), the worker can
observe a non-NULL vq->cb paired with a NULL vq->private (causing a NULL
pointer dereference in vhost_vdpa_virtqueue_cb()) or continue executing
an in-flight callback after vhost_vring_ioctl() frees the old
eventfd_ctx.

Protect vq->cb and vq->private updates in vdpasim_set_vq_cb() with
vdpasim->mutex so callback teardown waits for any in-progress worker
callback and updates are atomic with respect to the dataplane.

Fixes: 2c53d0f64c06 ("vdpasim: vDPA device simulator")
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/vdpa/vdpa_sim/vdpa_sim.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/vdpa/vdpa_sim/vdpa_sim.c b/drivers/vdpa/vdpa_sim/vdpa_sim.c
index 97d437d..06359e7 100644
--- a/drivers/vdpa/vdpa_sim/vdpa_sim.c
+++ b/drivers/vdpa/vdpa_sim/vdpa_sim.c
@@ -349,8 +349,10 @@ static void vdpasim_set_vq_cb(struct vdpa_device *vdpa, u16 idx,
 	struct vdpasim *vdpasim = vdpa_to_sim(vdpa);
 	struct vdpasim_virtqueue *vq = &vdpasim->vqs[idx];
 
+	mutex_lock(&vdpasim->mutex);
 	vq->cb = cb->callback;
 	vq->private = cb->private;
+	mutex_unlock(&vdpasim->mutex);
 }
 
 static void vdpasim_set_vq_ready(struct vdpa_device *vdpa, u16 idx, bool ready)

