From: Bin Luo <luob87709@gmail.com>
To: David Airlie <airlied@redhat.com>, Gerd Hoffmann <kraxel@redhat.com>, 
 Dmitry Osipenko <dmitry.osipenko@collabora.com>
Cc: Gurchetan Singh <gurchetansingh@chromium.org>, 
 Chia-I Wu <olvaffe@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Simona Vetter <simona@ffwll.ch>, dri-devel@lists.freedesktop.org, 
 virtualization@lists.linux.dev, linux-kernel@vger.kernel.org
Subject: [PATCH v2 0/2] drm/virtio: fix teardown workqueue UAF and unplug
 BO leak
Date: Mon, 07 Dec 2026 20:35:19 +0800
Message-ID: <20261207123519.523-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796646919; l=2188;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=iYh4XJIFFvl7TrKYSFNsTiJFQ/PohJe9OlkhH+V0fn8=;
 b=TjGdA4Xt/GhbRQ5yJ/5KORxP4zkrba/hUaY3f9aHAUY0KD6/I7fKBN7Duw/85zHqB135DuwPS
 ncNEUVp8damC/UV9kypNMv4sSY4wn/hQGeOGkAe4JaV4HuDeQb7akvt
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series fixes two device teardown and unplug bugs in the
virtio-gpu driver reproduced on v7.4-rc4 in QEMU KVM with KASAN,
Lockdep, and DEBUG_OBJECTS enabled:

1. Patch 1 fixes the teardown ordering in virtio_gpu_deinit(),
   virtio_gpu_init() error cleanup, and virtgpu_freeze():
   - Stop config_changed_work with disable_work_sync() before
     virtio_reset_device() so an in-flight config worker does not stall
     5s on resp_wq or access config space after reset, then reset the
     virtio device before stopping ctrlq.dequeue_work and
     cursorq.dequeue_work and flushing obj_free_work.
   - In virtgpu_freeze(), flush ctrlq.dequeue_work and obj_free_work
     and drain ctrlq/cursorq before virtio_reset_device() so
     obj_free_work never runs against a reset device.
   - Manage vgdev->obj_restore_lock with drmm_mutex_init() and guard
     virtio_gpu_notify() with drm_dev_enter()/drm_dev_exit().

2. Patch 2 fixes a GEM object array reference leak on control-queue
   submission failure paths in virtio_gpu_queue_ctrl_sgs() and
   virtio_gpu_queue_fenced_ctrl_buffer() when the device is unplugged
   or vmalloc_to_sgt() fails, eliminating the resulting
   "Memory manager not clean during takedown" warning in
   drm_mm_takedown().

Changes in v2:
- Patch 1: Move disable_work_sync(&vgdev->config_changed_work) before
  virtio_reset_device() in virtio_gpu_deinit() and err_reset_device.
- Patch 1: In virtgpu_freeze(), flush ctrlq.dequeue_work and
  obj_free_work and re-drain ctrlq before virtio_reset_device() instead
  of flushing obj_free_work after device reset.
- Patch 1: Add missing Fixes tags (54a970048296, cad6a879a7fb,
  377939b713ca).
- Patch 2: Add missing Fixes tag (a46991b334f6).

Bin Luo (2):
  drm/virtio: fix teardown ordering of workqueues and device reset
  drm/virtio: release vbuf->objs on control queue submission failure

 drivers/gpu/drm/virtio/virtgpu_drv.c | 21 +++++++++++++++++++--
 drivers/gpu/drm/virtio/virtgpu_kms.c | 20 ++++++++++++++------
 drivers/gpu/drm/virtio/virtgpu_vq.c  | 28 ++++++++++++++++++++++------
 3 files changed, 55 insertions(+), 14 deletions(-)

-- 
2.43.0


