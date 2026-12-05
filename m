From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 05 Dec 2026 18:15:07 +0000
Subject: [PATCH 6.18.y] drm/pagemap: Fix folio allocation fallback and
 use-after-put
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-drm-pagemap-618-v1-1-0a898655ff8f@certik.com>
X-B4-Tracking: v=1; b=H4sIAKpUFGsC/12Nyw7CIBREf6W5a28FopT4K8YFj2uLsUCgGk3Tf
 xd053JOZs6sUCh7KnDqVsj09MXHUAPfdWAnHUZC72oGwYTkgh3R5RmTHmnWCSVXaJgcmB4Uk+4
 AdZUyXf3razyD7Lnq33D58fIwN7JL07Wm0YXQZB3s1FCh4JYY79j4/u8Gtu0Dk2MgI6sAAAA=
X-Change-ID: 20261205-drm-pagemap-618-b0670a7806d4
In-Reply-To: <2026090916-glamour-directive-2a74@gregkh>
References: <2026090916-glamour-directive-2a74@gregkh>
To: stable@vger.kernel.org
Cc: Matthew Brost <matthew.brost@intel.com>, 
 Himal Prasad Ghimiray <himal.prasad.ghimiray@intel.com>, 
 dri-devel@lists.freedesktop.org, intel-xe@lists.freedesktop.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796494506; l=3936;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=St8o7os1YQZQOjRlayr8oAQxEvL8sy3/4aF3MTV9R5M=;
 b=+7e8udLTms9ZBMyRtAE5mkAC+Omirrs89KbHWxf/6kPCcCN+0Dz1+e1rZZ2GPsx+rXdmZIOod
 cUkLj+td0XPCTRnQrUQJDKHI2OE7+fW8AmmgESerdsaxEFpbqDXvFyw
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Matthew Brost <matthew.brost@intel.com>

commit df72e55e754c8d449321ddddad19a8bd3cb8d032 upstream.

drm_pagemap_migrate_populate_ram_pfn() had two issues when populating
RAM PFNs with higher-order folios:

1. The higher-order vma_alloc_folio()/folio_alloc() calls did not pass
   __GFP_NOWARN, so a THP allocation failure under memory pressure
   would spam the kernel log, and there was no fallback path despite a
   TODO comment stating one was needed. Add __GFP_NOWARN to the
   higher-order allocation and, on failure, fall back to order-0
   allocations for the entire range originally covered by the failed
   higher-order allocation, leaving MIGRATE_PFN_COMPOUND unset for
   those PFNs.

2. In the free_pages error path, order was computed via
   folio_order(page_folio(page)) *after* put_page(page) had already
   dropped the reference, resulting in a use-after-free/put when that
   was the last reference on the page. Compute order before releasing
   the page.

Introducing the fallback in 1. also requires the source page array
handed to ->copy_to_ram() to be built differently. Both callers only
populated the entry at the head of each source folio, relying on the
copy callback to derive the rest of the folio from the order recorded
in the matching drm_pagemap_addr. Once the destination has been demoted
to order-0 folios the drm_pagemap_addr entries are per-page, so a source
page is needed for every one of them; leaving them NULL makes the copy
callback stop after the first page and the remainder of the range is
never copied.

The source folio is only split later, by migrate_vma_pages() /
migrate_device_pages(), so its order cannot be used to detect the
demotion - test the destination for MIGRATE_PFN_COMPOUND instead. Factor
the array population out into drm_pagemap_migrate_populate_src_pages()
and use it from both drm_pagemap_evict_to_ram() and
__drm_pagemap_migrate_to_ram().

Fixes: ddeda6136038 ("drm/pagemap: Allocate folios when possible")
Cc: stable@vger.kernel.org
Assisted-by: GitHub_Copilot:claude-opus-5
Signed-off-by: Matthew Brost <matthew.brost@intel.com>
Reviewed-by: Himal Prasad Ghimiray <himal.prasad.ghimiray@intel.com>
Link: https://patch.msgid.link/20260902063504.3024362-2-matthew.brost@intel.com
[ adapted to 6.18.y: only the use-after-put hunk; no large device folios ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.18.y has no large device-private folios (no MIGRATE_PFN_COMPOUND
collection), so the order-0 fallback and the source page array rework
have nothing to demote here. Only the hunk that reads the folio order
before put_page() applies.

Tested on v6.18.66:
- x86_64 allmodconfig W=1 build of drivers/gpu/drm/drm_pagemap.o, base
  vs patched, no new warnings
- booted base and patched kernels under QEMU/KVM with Xe, GPU SVM and
  DEVICE_PRIVATE built in; the xe_migrate KUnit suite ran on both with
  the same two skips (no Xe GPU in the guest). The allocation failure
  path itself was not exercised at runtime.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/gpu/drm/drm_pagemap.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/drm_pagemap.c b/drivers/gpu/drm/drm_pagemap.c
index 4cd5182f8205..59459adf84cc 100644
--- a/drivers/gpu/drm/drm_pagemap.c
+++ b/drivers/gpu/drm/drm_pagemap.c
@@ -532,11 +532,11 @@ static int drm_pagemap_migrate_populate_ram_pfn(struct vm_area_struct *vas,
 		if (!page)
 			goto next_put;
 
+		order = folio_order(page_folio(page));
+
 		put_page(page);
 		mpfn[i] = 0;
 
-		order = folio_order(page_folio(page));
-
 next_put:
 		i += NR_PAGES(order);
 	}

---
base-commit: 2c7bb1d0212c23234a9f85123eb7a36eecc76776
change-id: 20261205-drm-pagemap-618-b0670a7806d4

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

