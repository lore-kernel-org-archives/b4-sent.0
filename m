From: Chanwoo Park <pcw1658@gmail.com>
Date: Fri, 01 Jan 2027 00:22:22 +0900
Subject: [PATCH] intel_idle: add Wildcat Lake support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-intel-idle-wildcatlake-v1-1-074c8b5ca52c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMUQrCMBCE4auUfTaQrGLRq4gPaTppV0OUJLWF0
 rsb7eM3MP9KGUmQ6dqslPCRLK9YYQ4NudHGAUr6amLNrTbaKIkFoY4BapbQO1uCfUJ5y8eLYT5
 1/kz1/E7wsvzDt/vuPHUPuPKr0bZ9AduB3oJ6AAAA
X-Change-ID: 20270101-intel-idle-wildcatlake-fa2391224bf6
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Artem Bityutskiy <artem.bityutskiy@linux.intel.com>, 
 Len Brown <lenb@kernel.org>
Cc: linux-pm@vger.kernel.org, Chanwoo Park <pcw1658@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798730541; l=1476;
 i=pcw1658@gmail.com; s=20261231; h=from:subject:message-id;
 bh=/lAG+YWHWuCRaK24SGRah6/1Yo3dSCFhJxMx+7mSI60=;
 b=SOK0zslrHyKDJfOVsQLBSF4+d65zmHTmCFHe1TWRbzCLFyYN4+BQmL3Qj/2qWY53rxBDGILDm
 ANIcUctGZc9BZVuWFREOBKyyIggD8A6nn1PZRK687ZJZm5dpq5wuNaS
X-Developer-Key: i=pcw1658@gmail.com; a=ed25519;
 pk=nhPk1g8Olo1Anc9sKGQp99ThZKX06Z4+sUzzZslmvmU=
X-Endpoint-Received: by B4 Relay for pcw1658@gmail.com/20261231 with auth_id=2066
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Wildcat Lake (INTEL_WILDCATLAKE_L) shares the Panther Lake C-state table
(idle_cpu_ptl), but is currently missing from intel_idle_ids[]. Without
this entry, intel_idle falls back to ACPI _CST, losing C1E, omitting
CPUIDLE_FLAG_TLB_FLUSHED on C6S, and using uncalibrated C10 exit latency /
target residency values.

Add INTEL_WILDCATLAKE_L mapped to &idle_cpu_ptl.

Tested on an HP OmniBook 5 (Intel Core 5 320 / Wildcat Lake): C1E is
restored, C10/PC10 residency and S0i2.2 sleep work cleanly with reduced
idle power draw.

Signed-off-by: Chanwoo Park <pcw1658@gmail.com>
---
 drivers/idle/intel_idle.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/idle/intel_idle.c b/drivers/idle/intel_idle.c
index c23706f0a..993dbb66d 100644
--- a/drivers/idle/intel_idle.c
+++ b/drivers/idle/intel_idle.c
@@ -1717,6 +1717,7 @@ static const struct x86_cpu_id intel_idle_ids[] __initconst = {
 	X86_MATCH_VFM(INTEL_ALDERLAKE_L,	&idle_cpu_adl_l),
 	X86_MATCH_VFM(INTEL_METEORLAKE_L,	&idle_cpu_mtl_l),
 	X86_MATCH_VFM(INTEL_PANTHERLAKE_L,	&idle_cpu_ptl),
+	X86_MATCH_VFM(INTEL_WILDCATLAKE_L,	&idle_cpu_ptl),
 	X86_MATCH_VFM(INTEL_ATOM_GRACEMONT,	&idle_cpu_gmt),
 	X86_MATCH_VFM(INTEL_SAPPHIRERAPIDS_X,	&idle_cpu_spr),
 	X86_MATCH_VFM(INTEL_EMERALDRAPIDS_X,	&idle_cpu_spr),

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20270101-intel-idle-wildcatlake-fa2391224bf6

Best regards,
--  
Chanwoo Park <pcw1658@gmail.com>

