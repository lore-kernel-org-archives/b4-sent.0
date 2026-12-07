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
Subject: [PATCH 0/2] drm/virtio: fix teardown workqueue UAF and unplug BO
 leak
Date: Mon, 07 Dec 2026 14:53:18 +0800
Message-ID: <20261207065318.514-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796626398; l=1883;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=UWjtrn4UZaX+ZYCTk96Dvz7L/YPsFOREaxlZGSDJHWE=;
 b=TMvZDnTwPeyMs7Mz9g1CgEyzWdH4Kdno757rWmZEcroGV7KXSNh7VWan1kZxzCwt8l4wRKh7r
 A4KSQ1YXHjcAHG1sD/XVZf4k6c61rWDxcRq4Ds2pG++/SXJL43M+fOS
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series fixes two device teardown and unplug bugs in the
virtio-gpu driver discovered by static audit and reproduced in QEMU KVM
with KASAN, Lockdep, and DEBUG_OBJECTS enabled:

1. Patch 1 fixes the teardown ordering in virtio_gpu_deinit(),
   virtio_gpu_init() error cleanup, and virtgpu_freeze():
   - Reset the virtio device before stopping config_changed_work,
     ctrlq.dequeue_work, and cursorq.dequeue_work so live interrupts
     cannot re-queue dequeue workers after flush_work() and race with
     del_vqs() (KASAN slab-use-after-free in virtqueue_disable_cb()).
   - Flush obj_free_work after ctrlq.dequeue_work has been stopped (not
     before), because virtio_gpu_dequeue_ctrl_func() schedules
     obj_free_work via virtio_gpu_array_put_free_delayed().
   - Manage vgdev->obj_restore_lock with drmm_mutex_init() instead of
     destroying it in virtio_gpu_deinit(), and guard virtio_gpu_notify()
     with drm_dev_enter()/drm_dev_exit(), so late GEM object release
     after device removal cannot lock a destroyed mutex or kick freed
     virtqueues.

2. Patch 2 fixes a GEM object array reference leak on control-queue
   submission failure paths in virtio_gpu_queue_ctrl_sgs() and
   virtio_gpu_queue_fenced_ctrl_buffer() when the device is unplugged
   or vmalloc_to_sgt() fails, eliminating the resulting
   "Memory manager not clean during takedown" warning in
   drm_mm_takedown().

Bin Luo <luob87709@gmail.com> (2):
  drm/virtio: fix teardown ordering of workqueues and device reset
  drm/virtio: release vbuf->objs on control queue submission failure

 drivers/gpu/drm/virtio/virtgpu_drv.c |    6 +++++-
 drivers/gpu/drm/virtio/virtgpu_kms.c |   20 ++++++++++++++------
 drivers/gpu/drm/virtio/virtgpu_vq.c  |   28 ++++++++++++++++++++++------
 3 files changed, 41 insertions(+), 13 deletions(-)
-- 
2.43.0

