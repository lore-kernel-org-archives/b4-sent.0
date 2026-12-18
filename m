From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org
Cc: Ekansh Gupta <ekansh.gupta@oss.qualcomm.com>, 
 Arnd Bergmann <arnd@arndb.de>, Jianping Li <jianping.li@oss.qualcomm.com>, 
 Jialin Yang <zeshimengxin71453@gmail.com>
Subject: [PATCH v2 0/2] misc: fastrpc: fix Audio PD remote heap allocation
 and warm reboot
Date: Fri, 18 Dec 2026 18:21:18 +0800
Message-Id: <20261218-fastrpc-reusable-cma-v2-0-e7a1a8d46eef@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797589278; l=4636;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=SK72HBmhApAJDk0msxAvkA10g5YX/58W3SugM/jLMWs=;
 b=POcEL0WY4wP2E4gOYokfQ08j+PN+XEMIxfFmFFZ1OEhehMvIH5alFI2qPFScMDji3shJWZFUY
 ebK1DukVvp7Bh+DjI7X7I5X2rJjo0+JsAyYqD0JNgSmAn8YzpX+r0Rs
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 9e47ad9c562e ("misc: fastrpc: Allocate entire reserved
memory for Audio PD in probe"), the FastRPC driver assigns the Audio PD
reserved-memory region to the DSP during rpmsg probe without allocating
it from the device's DMA pool.  For reusable shared-dma-pool regions
backed by CMA, the pages remain in the buddy allocator as MIGRATE_CMA
while the DSP owns them; any HLOS access through CMA, dma-heap or page
migration then touches XPU-protected memory and can hard-lock a CPU.

Patch 1 allocates the entire region from the device DMA pool with
dma_alloc_attrs(..., DMA_ATTR_NO_KERNEL_MAPPING) before
qcom_scm_assign_mem(), verifies that the returned DMA address matches
the reserved-memory range, and caches the region and its DMA cookie only
after the assignment succeeds.  Whether the region is backed by a DMA
pool is derived from the return value of
devm_of_reserved_mem_device_init() instead of preprocessor conditionals
on struct device fields; plain no-map regions or kernels without the DMA
pool allocators keep the previous handling.  The DMA mask and channel
lock are initialized before the reserved-memory init, and probe error
and remove paths release the cached region.

Patch 2 handles warm reboot: driver remove does not run during reboot,
so a probe-time SCM assignment stays in place if the Audio PD never
received the heap.  A reboot notifier returns the unused region to the
HLOS and frees the DMA allocation, while leaving it assigned when the
Audio PD was initialized.  The release helper atomically checks and
detaches the region under cctx->lock, the static-process path rechecks
the region under the same lock, and fastrpc_rpmsg_remove() unregisters
the blocking reboot notifier before teardown.  The notifier is only
registered for channels with a cached remote heap, and unregistered
conditionally when notifier_call is set, with the notifier block placed
at the end of struct fastrpc_channel_ctx to keep the field layout
unchanged.

Base: char-misc-linus at <0c2bc7e77f8a46125d6da37a048612fe7dd4be24>.

Compatibility with char-misc-next: commit 5bdab8e3f765 ("misc: fastrpc:
map ADSP remote heap into remoteproc IOMMU domain") adds an IOMMU
mapping path and fastrpc_remote_heap_release(), and later char-misc-next
commits replace of_platform_populate() in probe, so this series does not
apply textually on top of char-misc-next.  When rebased, the
dma_alloc_attrs() allocation must happen before fastrpc_remote_heap_map()
as well, and the DMA buffer must be freed after
fastrpc_remote_heap_release() (which handles both IOMMU unmap and SCM
unassign).

Compile-tested with CONFIG_QCOM_FASTRPC=m and W=1 for all four
combinations of CONFIG_DMA_CMA and CONFIG_DMA_DECLARE_COHERENT (both
enabled, only CMA, only coherent, both disabled).

The corresponding downstream implementation was tested on Xiaomi Mi Pad
5 Pro (xiaomi-elish, SM8250, CSOT panel) with Linux 7.3.8:
- Before the fix, accessing the 8 MiB reusable CMA adsp-rpc-remote-heap
  region hung CPUs; bisect narrowed it to that regression commit.
- With the fix, the 8 MiB region at 0xff800000 is allocated from the
  reusable CMA pool (adsp-rpc-remote-heap), with zero allocation
  failures, zero heap errors, and clean device stress.
- Two consecutive warm reboots succeeded cleanly (tested both with lockup
  detectors and netconsole enabled and with default boot parameters), and
  sustained storage/memory stress ran with zero lockups.

Changes in v2:
- Resent as clean plain-text patches without mail-client line wrapping.
- Addressed Greg's review comments on the v1 series:
  - Removed the new bool and kept struct layout clean: only
    remote_heap_cookie is added after remote_heap_size in patch 1, and
    reboot_nb is at the end of struct fastrpc_channel_ctx in patch 2.
  - Removed all #ifdefs and fastrpc_has_dma_pool(); probe passes
    has_dma_pool = !devm_of_reserved_mem_device_init(), and the region is
    cached only after qcom_scm_assign_mem() succeeds.
  - Kept Fixes tags on a single unbroken line; added per-patch changelogs
    below ---.
- v1:
  https://lore.kernel.org/r/CAJ5MVFLC4jO_y3jLg2GEfLiUfBrrajr1hdxc_zKnzdx+v8UNPA@mail.gmail.com/

Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>

Jialin Yang (2):
  misc: fastrpc: allocate reserved DMA pool before SCM assign
  misc: fastrpc: release unused remote heap on reboot

 drivers/misc/fastrpc.c | 212 +++++++++++++++++++++++++++++++++--------
 1 file changed, 174 insertions(+), 38 deletions(-)


base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
-- 
2.56.1


