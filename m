From: Bagus Hanindhito <hanindhito@bagus.my.id>
Subject: [PATCH 0/2] drm/xe: Fix dma-buf import of large system-memory BOs
 behind an IOMMU
Date: Tue, 08 Dec 2026 19:55:23 +0000
Message-Id: <20261208-xe-dmabuf-segsize-v1-0-e2c3d54001b5@bagus.my.id>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKtgGGsC/yXMSwqDMBRG4a3IHRswEUS7Fekgjz96C7UlV0UU9
 95Yh9/gnIMEiSH0KA5KWFn4M2XosiA/2mmA4pBNpjKNNlWrNqjwtm6JSjAI75ld8LaO8I2uKXf
 fhMjb/9k/b8viXvDzNaLz/AEPTIVedQAAAA==
X-Change-ID: 20261208-xe-dmabuf-segsize-d9dca3fec613
To: Matthew Brost <matthew.brost@intel.com>, 
 =?utf-8?q?Thomas_Hellstr=C3=B6m?= <thomas.hellstrom@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>
Cc: intel-xe@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Bagus Hanindhito <hanindhito@bagus.my.id>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796759732; l=2333;
 i=hanindhito@bagus.my.id; s=20261208; h=from:subject:message-id;
 bh=0BU9DCzRJOOjDOH5aQKmLTr29/vX5gON1HhUgh5D/Gc=;
 b=s5TDJHkWXUdlNhuYbWWuArK08NIQGeO1g4q8GMRyYC6wD/CKb/2O2TA8qkTMemnEZ0dbyYXfV
 aGRrhacsHefDCEnp6V2bcwCKrRiaU4YQEb0m9xAi+dwvMnIU5dWX02c
X-Developer-Key: i=hanindhito@bagus.my.id; a=ed25519;
 pk=0+Cz2ZVMrTO0M0BA4K5O3pTzRtODR/t9e15u1KX/sz4=
X-Endpoint-Received: by B4 Relay for hanindhito@bagus.my.id/20261208 with auth_id=1807
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With two Arc Pro B70 GPUs and the Intel IOMMU in DMA translation mode,
an 8 GiB host USM allocation in a Level Zero context that spans both
GPUs cannot be used from the second GPU. The first GPU exports the BO
and the second imports it; xe_dma_buf_map() builds the sg table with
drm_prime_pages_to_sg(), whose segments can come close to 4 GiB, and the
boundary padding in iommu_dma_map_sg() overflows sg->length.

On 6.17 this leaks IOMMU PTEs and floods the log with "DMA PTE ...
already set" (the IOMMU side is fixed by commit 1c8f6308e557
("iommu/dma: Catch scatterlist length overflows"), which turns it into
-EINVAL). xe then returns -EBUSY from VM_BIND, which the compute runtime
retries forever. On drm-tip (7.4.0-rc5) there is no leak, but the
process still spins in VM_BIND -> xe_dma_buf_map() until it is killed
(56 minutes in one run).

Patch 1 caps the segment size with xe_sg_segment_size() of the
importer, as xe already does for its own TT sg tables. Patch 2 returns
the real mapping error instead of -EBUSY, so that a mapping failure is
reported instead of retried.

Bug report: https://gitlab.freedesktop.org/drm/xe/kernel/-/issues/9944

The fix is in xe only. An alternative is to cap the segment size in
drm_prime_pages_to_sg() for all drivers, but that function only knows
the exporting device, while the boundary that matters is the
importer's.

Tested on drm-tip 7.4.0-rc5 (64148b3cf): with the series, host buffers
of 1 GiB to 24 GiB (17 runs, including 3 rounds of 8/12/16/24 GiB)
copy correctly to and from the second GPU with no DMAR errors or
warnings, and host<->GPU bandwidth is unchanged from 1 to 12 GiB on
both GPUs. Without it, the second 8 GiB run after boot hung as above.
Patch 1 was also tested backported to Ubuntu 6.17.0-41. The series
builds on drm-xe-next with W=1 and CONFIG_DRM_XE_WERROR.

---
Bagus Hanindhito (2):
      drm/xe: Limit the sg segment size of dma-buf mappings of TT BOs
      drm/xe: Return the mapping error from xe_dma_buf_map()

 drivers/gpu/drm/xe/xe_dma_buf.c | 33 ++++++++++++++++++++++++---------
 1 file changed, 24 insertions(+), 9 deletions(-)
---
base-commit: 56925d330c59897ce5b2e17d1b958f6dcedd4e23
change-id: 20261208-xe-dmabuf-segsize-d9dca3fec613

Best regards,
--  
Bagus Hanindhito <hanindhito@bagus.my.id>

