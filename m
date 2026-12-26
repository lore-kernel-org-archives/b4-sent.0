From: Scott Boudreaux <scott@elyanlabs.ai>
Date: Sat, 26 Dec 2026 12:38:25 -0600
Subject: [PATCH] powerpc/iommu: Fix 32-bit overflow in SG merge size check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-powerpc-iommu-sg-overflow-v1-1-bec6290809e2@elyanlabs.ai>
X-B4-Tracking: v=1; b=H4sIAKAJMGsC/yXMQQ6CQAxA0auQrm0CNTMxXsW4kKFgjdBJK2BCu
 LujLt/i/w2cTdjhXG1gvIiLTgXNoYJ0v00Do3TFQDXFhogw68qWE4qO44w+oC5s/VNXjOF0DNS
 Grg4RSp+Ne3n/3pfr3z63D06v7xD2/QOegPmjfQAAAA==
X-Change-ID: 20261222-powerpc-iommu-sg-overflow-658352b5d056
To: Madhavan Srinivasan <maddy@linux.ibm.com>, 
 Michael Ellerman <mpe@ellerman.id.au>, Nicholas Piggin <npiggin@gmail.com>, 
 "Christophe Leroy (CS GROUP)" <chleroy@kernel.org>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Shrikanth Hegde <sshegde@linux.ibm.com>
Cc: linuxppc-dev@lists.ozlabs.org, stable@vger.kernel.org, 
 Scott Boudreaux <scott@elyanlabs.ai>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798310304; l=3357;
 i=scott@elyanlabs.ai; s=victus; h=from:subject:message-id;
 bh=oLPJvso3WADRZFa3sryaZv2qB5AekEPTsy0dSbgpnfE=;
 b=dWbyIoj4OhsEjwcUFVAlW9/SGO5dQ8VmSMrWI/01TsKo9oUUx61MuqNxuSjpa4rZSn7KbD1nE
 SHkFt9Wxb2oCdj8+wqW253z1wE05SUnVDPk/QIroUMu2gFHSsTwudZ3
X-Developer-Key: i=scott@elyanlabs.ai; a=ed25519;
 pk=+/CfLlDemT0geBb/hcioJqI3RBGms8hI+Sm7vA06zcE=
X-Endpoint-Received: by B4 Relay for scott@elyanlabs.ai/victus with auth_id=1973
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ppc_iommu_map_sg() merges DMA-contiguous scatterlist entries as long as
the merged length stays within dma_get_max_seg_size(). Both dma_length
and length are unsigned int, so their sum is computed in 32 bits. When a
driver sets the maximum segment size to UINT_MAX, as amdgpu does, the
check can never be true, and dma_length wraps once a merged run reaches
4 GiB.

The caller then sees a DMA segment that is 4 GiB too short. A caller
that walks the DMA segments, as amdgpu does, covers 4 GiB less than it
mapped, so pages get wrong or no DMA addresses. ppc_iommu_unmap_sg()
later frees 4 GiB too few TCEs. Those entries stay valid and their DMA
address range stays allocated, although the pages behind them are
released.

On a POWER9 Talos II with a Radeon AI PRO R9700, one mapping of
5531959296 bytes came back with segment lengths that add up to
1236992000, exactly 4 GiB short.

The same machine had repeated EEH freezes of the GPU under ROCm tests,
with a TCE page fault as the first PHB error. A test set that froze the
card within 10 rounds in each of three attempts ran 80 rounds without
a freeze with this fix. The same kernel build with only this change
reverted froze in the first round.

Do the addition in 64 bits, so that the run is split before it can
overflow.

The overflow was found with the help of AI tools (OpenAI GPT-6.3 and
Anthropic Claude), which also drafted this fix and changelog. I confirmed
it by tracing the segment lengths on the hardware above and ran the tests
described here.

Fixes: 740c3ce66700 ("iommu sg merging: ppc: make iommu respect the segment size limits")
Cc: stable@vger.kernel.org
Signed-off-by: Scott Boudreaux <scott@elyanlabs.ai>
---
Tested on Debian's 7.3.4 kernel source with 64K pages, built with gcc 14.
arch/powerpc/kernel/iommu.c there is identical to mainline at the base
commit below. Mainline a79543c10b20 with this fix also builds and boots
on the same machine. I did not repeat the 80-round test there.

With the fix, six out of six mappings of the same size had the right
total length, and two of them were split at 4278190080 bytes.

The build with the change reverted used the same tree, config, compiler
and modules. Debian's stock 7.3.4 kernel also froze with this test set,
and ran 80 rounds without a freeze when booted with iommu=novmerge.

I did not capture the bad mapping at the moment of a freeze.

A reproducer is available to maintainers on request.
---
 arch/powerpc/kernel/iommu.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/powerpc/kernel/iommu.c b/arch/powerpc/kernel/iommu.c
index 1ae838463..af80bdde8 100644
--- a/arch/powerpc/kernel/iommu.c
+++ b/arch/powerpc/kernel/iommu.c
@@ -551,7 +551,7 @@ int ppc_iommu_map_sg(struct device *dev, struct iommu_table *tbl,
 			 * - allocated dma_addr isn't contiguous to previous allocation
 			 */
 			if (novmerge || (dma_addr != dma_next) ||
-			    (outs->dma_length + s->length > max_seg_size)) {
+			    ((unsigned long)outs->dma_length + s->length > max_seg_size)) {
 				/* Can't merge: create a new segment */
 				segstart = s;
 				outcount++;

---
base-commit: 204d9a62039b78714199e4e77b03d07618af1f3e
change-id: 20261222-powerpc-iommu-sg-overflow-658352b5d056

Best regards,
--  
Scott Boudreaux <scott@elyanlabs.ai>

