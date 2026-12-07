From: Bin Luo <luob87709@gmail.com>
To: David Airlie <airlied@redhat.com>, Gerd Hoffmann <kraxel@redhat.com>, 
 Dmitry Osipenko <dmitry.osipenko@collabora.com>
Cc: Gurchetan Singh <gurchetansingh@chromium.org>, 
 Chia-I Wu <olvaffe@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Simona Vetter <simona@ffwll.ch>, dri-devel@lists.freedesktop.org, 
 virtualization@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v2 2/2] drm/virtio: release vbuf->objs on control queue
 submission failure
Date: Mon, 07 Dec 2026 20:35:21 +0800
Message-ID: <20261207123519.523-3-luob87709@gmail.com>
In-Reply-To: <20261207123519.523-1-luob87709@gmail.com>
References: <20261207123519.523-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796646919; l=3586;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=0XT1t/sJARMBnjP1takPGT/Nki4ljsZ3+SQxx9gKcw0=;
 b=KTSI9NOBJBUlEIGdqGcT91teZM/dCNzK5ZydJp5fzZQgXUuSqqzkrQALi/JVMea5oGRk/4fdE
 2Z14yhhgWD+DV+wxD3MTHTcSK/Ssem9GC0ubfK4tHlbnAOsvzawXcRR
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

Callers of virtio_gpu_queue_ctrl_buffer() and
virtio_gpu_queue_fenced_ctrl_buffer() that attach a GEM object array to
vbuf->objs transfer ownership of that reference array to the submission
path and do not free vbuf->objs on error.

When virtio_gpu_queue_ctrl_sgs() aborts because drm_dev_enter() fails
or vgdev->vqs_released is set during device unplug, it unlocks the
reservation objects (if fenced) and calls free_vbuf(), but never calls
virtio_gpu_array_put_free(vbuf->objs).  Similarly, when
vmalloc_to_sgt() fails in virtio_gpu_queue_fenced_ctrl_buffer(), both
vbuf and vbuf->objs are leaked.

Under concurrent userspace submissions (such as
DRM_IOCTL_VIRTGPU_TRANSFER_TO_HOST) during PCI unbind, leaking
vbuf->objs pins the GEM objects past device removal and triggers:

  Memory manager not clean during takedown.
  WARNING: drivers/gpu/drm/drm_mm.c:965 at drm_mm_takedown+0x40/0x60
  Call Trace:
   drm_managed_release+0x155/0x450
   drm_dev_put.part.0+0x94/0xe0
   virtio_dev_remove+0xbf/0x1f0

Fix this by saving vbuf->objs before freeing vbuf and releasing it with
virtio_gpu_array_put_free() (after drm_dev_exit() where applicable) on
all three error paths, and freeing vbuf in the !sgt error path.

Reproduced on v7.4-rc4 in QEMU KVM under concurrent
DRM_IOCTL_VIRTGPU_TRANSFER_TO_HOST traffic and PCI driver unbind/bind
(46/46 cycles triggered drm_mm_takedown() before the fix; 0/55 cycles
after).

Fixes: b1df3a2b24a9 ("drm/virtio: add drm_driver.release callback.")
Fixes: e1218b8c0cc1 ("drm/virtio: Use vmalloc for command buffer allocations.")
Fixes: a46991b334f6 ("drm/virtio: abort virtqueue wait on device removal to avoid hung task")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Add Fixes tag for a46991b334f6.

 drivers/gpu/drm/virtio/virtgpu_vq.c | 22 ++++++++++++++++------
 1 file changed, 16 insertions(+), 6 deletions(-)

diff --git a/drivers/gpu/drm/virtio/virtgpu_vq.c b/drivers/gpu/drm/virtio/virtgpu_vq.c
index 0a4b0d86e91d..292312589d65 100644
--- a/drivers/gpu/drm/virtio/virtgpu_vq.c
+++ b/drivers/gpu/drm/virtio/virtgpu_vq.c
@@ -437,9 +437,12 @@ static int virtio_gpu_queue_ctrl_sgs(struct virtio_gpu_device *vgdev,
 	int ret, idx;
 
 	if (!drm_dev_enter(vgdev->ddev, &idx)) {
-		if (fence && vbuf->objs)
-			virtio_gpu_array_unlock_resv(vbuf->objs);
+		struct virtio_gpu_object_array *objs = vbuf->objs;
+
+		if (fence && objs)
+			virtio_gpu_array_unlock_resv(objs);
 		free_vbuf(vgdev, vbuf);
+		virtio_gpu_array_put_free(objs);
 		return -ENODEV;
 	}
 
@@ -459,10 +462,13 @@ again:
 		 * synchronize_srcu() wait in drm_dev_unplug().
 		 */
 		if (vgdev->vqs_released) {
-			if (fence && vbuf->objs)
-				virtio_gpu_array_unlock_resv(vbuf->objs);
+			struct virtio_gpu_object_array *objs = vbuf->objs;
+
+			if (fence && objs)
+				virtio_gpu_array_unlock_resv(objs);
 			free_vbuf(vgdev, vbuf);
 			drm_dev_exit(idx);
+			virtio_gpu_array_put_free(objs);
 			return -ENODEV;
 		}
 		goto again;
@@ -542,8 +548,12 @@ static int virtio_gpu_queue_fenced_ctrl_buffer(struct virtio_gpu_device *vgdev,
 			sgt = vmalloc_to_sgt(vbuf->data_buf, vbuf->data_size,
 					     &sg_ents);
 			if (!sgt) {
-				if (fence && vbuf->objs)
-					virtio_gpu_array_unlock_resv(vbuf->objs);
+				struct virtio_gpu_object_array *objs = vbuf->objs;
+
+				if (fence && objs)
+					virtio_gpu_array_unlock_resv(objs);
+				free_vbuf(vgdev, vbuf);
+				virtio_gpu_array_put_free(objs);
 				return -ENOMEM;
 			}
 
-- 
2.43.0


