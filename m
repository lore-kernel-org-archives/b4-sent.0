From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org
Cc: Ekansh Gupta <ekansh.gupta@oss.qualcomm.com>, 
 Arnd Bergmann <arnd@arndb.de>, Jianping Li <jianping.li@oss.qualcomm.com>, 
 Markus Elfring <Markus.Elfring@web.de>, 
 Jialin Yang <zeshimengxin71453@gmail.com>
Subject: [PATCH v4 0/2] misc: fastrpc: fix Audio PD remote heap allocation
 and warm reboot
Date: Wed, 23 Dec 2026 07:57:55 +0800
Message-Id: <20261222-fastrpc-reusable-cma-v4-0-061ab02e6c56@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797983875; l=5177;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=KbNDcJ1/piFA5IKjHyyUEakYru/qiounP6HZzdrmj8g=;
 b=T86vhFT15x0NjDj9uly9UZ+D84YUR5vCuSJWNYhyTFpuJwBsdEhHzz1El4kXBbJ+3QxPt2zUo
 /YxI5fdy+EPAFeE6s+Xqk6bvbCQJuRshgBUQ8FFy/32mAKt6ljehqbS
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 9e47ad9c562e ("misc: fastrpc: Allocate entire reserved
memory for Audio PD in probe"), the FastRPC driver assigns the Audio PD
reserved-memory region to the DSP during rpmsg probe without allocating
it from the device's CMA pool.  For reusable shared-dma-pool regions
backed by CMA, the pages remain in the buddy allocator as MIGRATE_CMA
while the DSP owns them; any HLOS access through CMA, dma-heap or page
migration then touches XPU-protected memory and can hard-lock a CPU.

Patch 1 handles reusable CMA regions for ADSP_DOMAIN_ID channels: when
the channel's DT memory-region carries the "reusable" property, probe
requires devm_of_reserved_mem_device_init() to succeed, allocates and
zeroes the entire region with dma_alloc_coherent() before calling
qcom_scm_assign_mem(), and verifies that the returned DMA address
matches the reserved-memory range.  The region and coherent pointer are
cached for ADSP_DOMAIN_ID only after SCM assignment succeeds and
released on probe errors and remove.  no-map regions (including
non-power-of-two shared-dma-pool regions) and SDSP channels are left
untouched.  Reads of rpdev and remote_heap_addr/remote_heap_size in
fastrpc_init_create_static_process() are guarded under cctx->lock,
returning -EPIPE first after removal and keeping dev_err() outside the
spinlock.

Patch 2 handles warm reboot/power-off: driver remove does not run during
reboot, so a probe-time SCM assignment stays in place if the Audio PD
never received the heap.  Implement fastrpc_driver.drv.shutdown to
return the unused region to HLOS and free the coherent CMA allocation
for ADSP_DOMAIN_ID channels under device_shutdown() + device_lock(dev),
avoiding a reboot notifier block in struct fastrpc_channel_ctx and
closing the async probe-vs-reboot window.  A monotonic remote_heap_sent
latch (in the existing padding after audio_init_mem) prevents shutdown
from revoking a heap after an invoke attempt may have already delivered
it to the DSP.

Base: char-misc-linus at <0c2bc7e77f8a46125d6da37a048612fe7dd4be24>.

Compatibility with char-misc-next: commit 5bdab8e3f765 ("misc: fastrpc:
map ADSP remote heap into remoteproc IOMMU domain") adds an IOMMU
mapping path and fastrpc_remote_heap_release(), and later char-misc-next
commits replace of_platform_populate() in probe, so this series does not
apply textually on top of char-misc-next.  When rebased, the
dma_alloc_coherent() allocation must happen before
fastrpc_remote_heap_map() as well, and the buffer must be freed after
fastrpc_remote_heap_release().

Compile-tested with CONFIG_QCOM_FASTRPC=m and W=1 on arm64 (clang) and
x86_64 (gcc), with CONFIG_DMA_CMA enabled and disabled, both after patch
1 alone and with the full series applied.

The corresponding downstream fix was tested on Xiaomi Mi Pad 5 Pro
(xiaomi-elish, SM8250, CSOT panel) with Linux 7.3.8:
- Before the fix, accessing the 8 MiB reusable CMA adsp-rpc-remote-heap
  region hung CPUs; bisect narrowed it to commit 9e47ad9c562e.
- With the fix, the 8 MiB region at 0xff800000 is allocated from the
  reusable CMA pool with zero allocation failures and clean stress runs.
- Consecutive warm reboots succeeded cleanly (tested both with lockup
  detectors/netconsole enabled and with default boot parameters).

Changes in v4:
- Addressed Sashiko AI review findings on v3:
  - Replaced the reboot notifier with fastrpc_driver.drv.shutdown
    (fastrpc_rpmsg_shutdown()), closing the probe-vs-reboot race under
    device_shutdown() + device_lock(dev) and dropping reboot_nb from
    struct fastrpc_channel_ctx.
  - Checked !cctx->rpdev first under cctx->lock in
    fastrpc_init_create_static_process() (returning -EPIPE before
    touching fl->sctx->dev) and moved dev_err() outside the spinlock.
  - Scoped __free(device_node) rmem_np to the ADSP_DOMAIN_ID block so
    the node reference is released before qcom_scm_assign_mem().
- v3:
  https://lore.kernel.org/r/20261220-fastrpc-reusable-cma-v3-0-7eae4da1d12b@gmail.com/

Changes in v3:
- Restricted full-region allocation, caching, teardown and reboot
  release strictly to ADSP_DOMAIN_ID and DT "reusable" CMA regions;
  failed closed on reserved-memory init errors; switched to
  dma_alloc_coherent()/dma_free_coherent(); added monotonic
  remote_heap_sent latch; adopted scoped_guard(spinlock_irqsave, ...)
  per Markus Elfring.
- v2:
  https://lore.kernel.org/r/20261218-fastrpc-reusable-cma-v2-0-e7a1a8d46eef@gmail.com/

Changes in v2:
- Resent without mail-client line wrapping; addressed Greg's v1 review
  comments (removed redundant bool and all #ifdefs, single-line Fixes).
- v1:
  https://lore.kernel.org/r/CAJ5MVFLC4jO_y3jLg2GEfLiUfBrrajr1hdxc_zKnzdx+v8UNPA@mail.gmail.com/

Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>

Jialin Yang (2):
  misc: fastrpc: allocate reusable CMA heap before SCM assign
  misc: fastrpc: release unused remote heap on shutdown

 drivers/misc/fastrpc.c | 234 +++++++++++++++++++++++++++++++----------
 1 file changed, 179 insertions(+), 55 deletions(-)


base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
-- 
2.56.1


