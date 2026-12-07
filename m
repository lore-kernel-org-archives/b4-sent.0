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
Subject: [PATCH v2 1/2] drm/virtio: fix teardown ordering of workqueues and
 device reset
Date: Mon, 07 Dec 2026 20:35:20 +0800
Message-ID: <20261207123519.523-2-luob87709@gmail.com>
In-Reply-To: <20261207123519.523-1-luob87709@gmail.com>
References: <20261207123519.523-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796646919; l=8696;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=gXVY97OU05NS/lQT8eM95afXLtrVy1weQpLgFt2DDZ4=;
 b=+5DfsMv+oBLWHXMNpukPyN0kgXgMrdOOn9vKmYX1lcnEUNM5sBEirdisJZE2GsWz7Gs2wcmpX
 qrzZ3Vdzok8CRIFlba9kauyvpUuk6lk6ngkKzJS/HuZJ4Y8BsLN6kds
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

In virtio_gpu_deinit(), obj_free_work, ctrlq.dequeue_work,
cursorq.dequeue_work, and config_changed_work are flushed before
virtio_reset_device() disables device interrupts.  While the device is
still active, completion interrupts can re-queue ctrlq/cursorq dequeue
workers after flush_work() returns, allowing
virtio_gpu_dequeue_ctrl_func() to access vgdev->ctrlq.vq after
del_vqs() has freed it:

  BUG: KASAN: slab-use-after-free in virtqueue_disable_cb+0x218/0x260
  Read of size 4 at addr ffff888006f4c648 by task kworker/3:1/54
  Workqueue: events virtio_gpu_dequeue_ctrl_func
  Call Trace:
   virtqueue_disable_cb+0x218/0x260
   virtio_gpu_dequeue_ctrl_func+0xc6/0xa80
   process_one_work+0x8cf/0x19c0

  Freed by task 66:
   kfree+0x308/0x530
   vp_del_vq.isra.0+0x4d/0x170
   vp_del_vqs+0x1a8/0x980
   virtio_gpu_deinit+0x108/0x150
   virtio_gpu_remove+0x145/0x190

In addition, virtio_gpu_deinit() flushes obj_free_work before
ctrlq.dequeue_work, even though virtio_gpu_dequeue_ctrl_func()
schedules obj_free_work via virtio_gpu_array_put_free_delayed().  As a
result, obj_free_work can still run after virtio_gpu_deinit() calls
mutex_destroy(&vgdev->obj_restore_lock) or after drm_dev_put() frees
vgdev:

  DEBUG_LOCKS_WARN_ON(lock->magic != lock)
  WARNING: kernel/locking/mutex.c:625 at __mutex_lock+0xce4/0x24d0
  Workqueue: events virtio_gpu_array_put_free_work
  Call Trace:
   virtio_gpu_free_object+0xbd/0x1d0
   virtio_gpu_array_put_free.part.0+0xd6/0x130
   virtio_gpu_array_put_free_work+0x106/0x1e0

Similarly, calling mutex_destroy(&vgdev->obj_restore_lock) in
virtio_gpu_deinit() destroys the mutex while open DRM file descriptors
can still hold GEM objects; closing the file descriptor later invokes
virtio_gpu_free_object(), which locks vgdev->obj_restore_lock and calls
virtio_gpu_notify().

Fix these teardown hazards by:
- Permanently stopping config_changed_work with disable_work_sync()
  before virtio_reset_device() in virtio_gpu_deinit() and
  virtio_gpu_init()'s err_reset_device path (avoiding a 5-second
  resp_wq stall and post-reset config space accesses), then resetting
  the device before stopping ctrlq.dequeue_work and
  cursorq.dequeue_work with disable_work_sync() and flushing
  obj_free_work before virtio_gpu_reclaim_vbufs() and del_vqs().
- In virtgpu_freeze(), flushing ctrlq.dequeue_work and obj_free_work
  and draining ctrlq/cursorq before virtio_reset_device() (so
  obj_free_work never submits detach/unref commands or waits on fences
  against a reset device), then cancelling config_changed_work before
  reset and cancelling ctrlq/cursorq dequeue workers after reset before
  del_vqs().
- Managing vgdev->obj_restore_lock with drmm_mutex_init() so it lives
  until final DRM device release, and guarding virtio_gpu_notify() with
  drm_dev_enter()/drm_dev_exit() while clearing pending_commands before
  del_vqs().

Reproduced on v7.4-rc4 in QEMU KVM with virtio-gpu-pci under concurrent
TRANSFER_TO_HOST_2D traffic and PCI driver unbind/bind with KASAN,
Lockdep, and DEBUG_OBJECTS enabled, and verified clean across headless,
KMS/fbdev, and late-fd-close-after-unbind regression runs.

Fixes: edde9fc58e26 ("drm/virtio: Add missing virtqueue reset")
Fixes: f0c6cef7e717 ("drm/virtio: add worker for object release")
Fixes: 54a970048296 ("drm/virtio: Add support for saving and restoring virtio_gpu_objects")
Fixes: cad6a879a7fb ("drm/virtio: Freeze and restore hooks to support suspend and resume")
Fixes: 377939b713ca ("drm/virtio: fail init on display-info timeout")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Stop config_changed_work before virtio_reset_device() in
  virtio_gpu_deinit() and virtio_gpu_init()'s err_reset_device path.
- In virtgpu_freeze(), flush ctrlq.dequeue_work and obj_free_work and
  drain ctrlq again before virtio_reset_device() instead of flushing
  obj_free_work after device reset.
- Add Fixes tags for 54a970048296, cad6a879a7fb, and 377939b713ca.

 drivers/gpu/drm/virtio/virtgpu_drv.c | 21 +++++++++++++++++++--
 drivers/gpu/drm/virtio/virtgpu_kms.c | 20 ++++++++++++++------
 drivers/gpu/drm/virtio/virtgpu_vq.c  |  6 ++++++
 3 files changed, 39 insertions(+), 8 deletions(-)

diff --git a/drivers/gpu/drm/virtio/virtgpu_drv.c b/drivers/gpu/drm/virtio/virtgpu_drv.c
index 52c174f9bff7..e8e1be95c5e0 100644
--- a/drivers/gpu/drm/virtio/virtgpu_drv.c
+++ b/drivers/gpu/drm/virtio/virtgpu_drv.c
@@ -208,10 +208,24 @@ static int virtgpu_freeze(struct virtio_device *vdev)
 	if (vgdev->hibernated)
 		virtio_gpu_object_unref_all(vgdev);
 
-	flush_work(&vgdev->obj_free_work);
+	flush_work(&vgdev->config_changed_work);
 	flush_work(&vgdev->ctrlq.dequeue_work);
 	flush_work(&vgdev->cursorq.dequeue_work);
-	flush_work(&vgdev->config_changed_work);
+	flush_work(&vgdev->obj_free_work);
+
+	error = virtio_gpu_wait_queue(&vgdev->ctrlq, vgdev->ctrlq.vq->num_max);
+	if (error) {
+		DRM_ERROR("ctrlq wait failed: %d\n", error);
+		goto err_resume;
+	}
+
+	/*
+	 * In-flight ctrlq completions during the wait above can queue
+	 * obj_free_work, which may submit detach/unref commands to ctrlq.
+	 * Flush them and drain ctrlq again before resetting the device.
+	 */
+	flush_work(&vgdev->ctrlq.dequeue_work);
+	flush_work(&vgdev->obj_free_work);
 
 	error = virtio_gpu_wait_queue(&vgdev->ctrlq, vgdev->ctrlq.vq->num_max);
 	if (error) {
@@ -225,7 +239,10 @@ static int virtgpu_freeze(struct virtio_device *vdev)
 		goto err_resume;
 	}
 
+	cancel_work_sync(&vgdev->config_changed_work);
 	virtio_reset_device(vdev);
+	cancel_work_sync(&vgdev->ctrlq.dequeue_work);
+	cancel_work_sync(&vgdev->cursorq.dequeue_work);
 	vdev->config->del_vqs(vdev);
 
 	return 0;
diff --git a/drivers/gpu/drm/virtio/virtgpu_kms.c b/drivers/gpu/drm/virtio/virtgpu_kms.c
index 1d4d3bf46a20..24df992c8537 100644
--- a/drivers/gpu/drm/virtio/virtgpu_kms.c
+++ b/drivers/gpu/drm/virtio/virtgpu_kms.c
@@ -201,7 +201,9 @@ int virtio_gpu_init(struct virtio_device *vdev, struct drm_device *dev)
 	INIT_LIST_HEAD(&vgdev->obj_free_list);
 	spin_lock_init(&vgdev->obj_free_lock);
 	INIT_LIST_HEAD(&vgdev->obj_restore_list);
-	mutex_init(&vgdev->obj_restore_lock);
+	ret = drmm_mutex_init(dev, &vgdev->obj_restore_lock);
+	if (ret)
+		goto err_vqs;
 
 #ifdef __LITTLE_ENDIAN
 	if (virtio_has_feature(vgdev->vdev, VIRTIO_GPU_F_VIRGL))
@@ -321,7 +323,13 @@ int virtio_gpu_init(struct virtio_device *vdev, struct drm_device *dev)
 	return 0;
 
 err_reset_device:
+	disable_work_sync(&vgdev->config_changed_work);
 	virtio_reset_device(vgdev->vdev);
+	disable_work_sync(&vgdev->ctrlq.dequeue_work);
+	disable_work_sync(&vgdev->cursorq.dequeue_work);
+	flush_work(&vgdev->obj_free_work);
+	virtio_gpu_reclaim_vbufs(vgdev);
+	atomic_set(&vgdev->pending_commands, 0);
 	virtio_gpu_modeset_fini(vgdev);
 err_scanouts:
 	virtio_gpu_free_vbufs(vgdev);
@@ -347,14 +355,14 @@ void virtio_gpu_deinit(struct drm_device *dev)
 	struct virtio_gpu_device *vgdev = dev->dev_private;
 
 	unregister_pm_notifier(&vgdev->pm_nb);
-	flush_work(&vgdev->obj_free_work);
-	flush_work(&vgdev->ctrlq.dequeue_work);
-	flush_work(&vgdev->cursorq.dequeue_work);
-	flush_work(&vgdev->config_changed_work);
+	disable_work_sync(&vgdev->config_changed_work);
 	virtio_reset_device(vgdev->vdev);
+	disable_work_sync(&vgdev->ctrlq.dequeue_work);
+	disable_work_sync(&vgdev->cursorq.dequeue_work);
+	flush_work(&vgdev->obj_free_work);
 	virtio_gpu_reclaim_vbufs(vgdev);
+	atomic_set(&vgdev->pending_commands, 0);
 	vgdev->vdev->config->del_vqs(vgdev->vdev);
-	mutex_destroy(&vgdev->obj_restore_lock);
 }
 
 void virtio_gpu_release(struct drm_device *dev)
diff --git a/drivers/gpu/drm/virtio/virtgpu_vq.c b/drivers/gpu/drm/virtio/virtgpu_vq.c
index d99fb9e326e8..0a4b0d86e91d 100644
--- a/drivers/gpu/drm/virtio/virtgpu_vq.c
+++ b/drivers/gpu/drm/virtio/virtgpu_vq.c
@@ -593,10 +593,14 @@ void virtio_gpu_panic_notify(struct virtio_gpu_device *vgdev)
 void virtio_gpu_notify(struct virtio_gpu_device *vgdev)
 {
 	bool notify;
+	int idx;
 
 	if (!atomic_read(&vgdev->pending_commands))
 		return;
 
+	if (!drm_dev_enter(vgdev->ddev, &idx))
+		return;
+
 	spin_lock(&vgdev->ctrlq.qlock);
 	atomic_set(&vgdev->pending_commands, 0);
 	notify = virtqueue_kick_prepare(vgdev->ctrlq.vq);
@@ -604,6 +608,8 @@ void virtio_gpu_notify(struct virtio_gpu_device *vgdev)
 
 	if (notify)
 		virtqueue_notify(vgdev->ctrlq.vq);
+
+	drm_dev_exit(idx);
 }
 
 static int virtio_gpu_queue_ctrl_buffer(struct virtio_gpu_device *vgdev,
-- 
2.43.0


