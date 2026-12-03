From: Junho Cha <junho.cha@xcena.com>
Date: Thu, 03 Dec 2026 17:31:09 +0900
Subject: [PATCH v2] cxl/region: Reject freeing the HPA of a region with
 attached targets
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-junhomax-fix-cxl-region-free-hpa-targets-v2-1-a2d3f70ceed8@xcena.com>
X-B4-Tracking: v=1; b=H4sIAMwoEWsC/52OQRLCIAxFr9JhbbTQasWV93BcpJgWHAUHsIPT6
 d2FegOXL8l/+TML5A0Fdqpm5mkywTibQWwqpjTakcDcMjNRiwPnooX722r3xASDSaDSAzyNOQO
 DJwL9QojoR4oB6mNzxA5bks2NZd3LU46sry7XH4d3fycVi79c9BgIeo9W6TLK8p2lFMtKmxCd/
 6w1J14UfzSaOHCQQkiktu72cn9OiixulXuy67IsX0Eh8+kNAQAA
X-Change-ID: 20261124-junhomax-fix-cxl-region-free-hpa-targets-0838a7a4e93d
To: Dave Jiang <dave.jiang@intel.com>, linux-cxl@vger.kernel.org
Cc: Ira Weiny <iweiny@kernel.org>, Vishal Verma <vishal.l.verma@intel.com>, 
 Jonathan Cameron <jic23@kernel.org>, Davidlohr Bueso <dave@stgolabs.net>, 
 linux-kernel@vger.kernel.org, Ben Cheatham <benjamin.cheatham@amd.com>, 
 Alison Schofield <alison.schofield@intel.com>, 
 Li Ming <ming.li@zohomail.com>, Richard Cheng <icheng@nvidia.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796286669; l=2357;
 i=junho.cha@xcena.com; s=20261113; h=from:subject:message-id;
 bh=HRUBGGftw62IazKssDJPleZHWprIGmgafQUjyUSc7iU=;
 b=Ej1OCYjcOzIHSj47XLU5r3kuO++XM6eS0b8JfbzaVijaCMsViT1wEkpGm7s/stj4eMdbLmP62
 hYAo4pt8T0JDrXZ9BvkhPKRxuXcWzm4bY8hTRGuccKwhUF4hhR7ka24
X-Developer-Key: i=junho.cha@xcena.com; a=ed25519;
 pk=OkFm4PnuJSze1AVqDdvnpHO7nnDQIheH2qYwg2a6Dyc=
X-Endpoint-Received: by B4 Relay for junho.cha@xcena.com/20261113 with auth_id=1507
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

free_hpa() only refuses once the region is CXL_CONFIG_ACTIVE. With
some targets attached, root can write 0 to size, which returns the
region to CXL_CONFIG_IDLE and lets interleave_ways,
interleave_granularity and size change while the attached endpoint
decoders keep their old settings.

The region can then be committed with endpoint decoders that do not
match it. If interleave_ways shrinks so that an attached target's
position is out of range, attaching targets until nr_targets reaches
the new interleave_ways can lead to a NULL dereference in
cxl_region_setup_targets(). Deleting the region and later unbinding
that target's memdev can lead to a use-after-free in
__cxl_decoder_detach(). All three were reproduced with cxl_test.

Refuse to free the HPA while any target is attached, and drop the
CXL_CONFIG_ACTIVE check, since a region reaches that state only once
all of its targets are attached. libcxl never writes 0 to size, so
cxl-cli is not affected.

Fixes: 384e624bb211 ("cxl/region: Attach endpoint decoders")
Cc: stable@vger.kernel.org
Signed-off-by: Junho Cha <junho.cha@xcena.com>
---
Tested with cxl_test on cxl/next. Writing 0 to size after detaching all
targets still works. Before commit b3a88225519c ("cxl/region: Consolidate
cxl_decoder_kill_region() and cxl_region_detach()"), the use-after-free
case only triggers a warning.
---
Changes in v2:
- Drop the CXL_CONFIG_ACTIVE check, which the new check makes dead code
  (Alison).
- Link to v1: https://patch.msgid.link/20261124-junhomax-fix-cxl-region-free-hpa-targets-v1-1-9229ae407595@xcena.com
---
 drivers/cxl/core/region.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/cxl/core/region.c b/drivers/cxl/core/region.c
index 237172b33f55..8b5a69490c7a 100644
--- a/drivers/cxl/core/region.c
+++ b/drivers/cxl/core/region.c
@@ -772,7 +772,8 @@ static int free_hpa(struct cxl_region *cxlr)
 	if (!p->res)
 		return 0;
 
-	if (p->state >= CXL_CONFIG_ACTIVE)
+	/* Attached targets hold the current geometry, detach them first */
+	if (p->nr_targets)
 		return -EBUSY;
 
 	cxlr->hpa_range = DEFINE_RANGE(0, -1);

---
base-commit: 32af7819352bae9c690ebe277a44eceb501d5c68
change-id: 20261124-junhomax-fix-cxl-region-free-hpa-targets-0838a7a4e93d

Best regards,
--  
Junho Cha <junho.cha@xcena.com>

