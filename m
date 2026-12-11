From: Yuyi Hu <guyues111@gmail.com>
Date: Fri, 11 Dec 2026 18:41:29 +0900
Subject: [PATCH 1/2] KVM: arm64: PMU: Never use a zero sample period for
 32bit overflow
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-pmu-overflow-period-v1-1-2e2438774a54@gmail.com>
References: <20261211-pmu-overflow-period-v1-0-2e2438774a54@gmail.com>
In-Reply-To: <20261211-pmu-overflow-period-v1-0-2e2438774a54@gmail.com>
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>, 
 Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, Andrew Jones <andrew.jones@linux.dev>
Cc: linux-arm-kernel@lists.infradead.org, kvmarm@lists.linux.dev, 
 Yuyi Hu <guyues111@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796982096; l=2092;
 i=guyues111@gmail.com; s=20261211; h=from:subject:message-id;
 bh=aTBJ00p5aS2H6NlTt1PnCXQIsS7Zo3VCLrgg4W3koMU=;
 b=RmE6eyIHFEHBgaNV/rx3KIwSwlExLcr6dPHcYToIq2jIHwzs6/XKjD3TRTizjT35CDJaDiU2p
 JaFkolQcYS6APVTpOzCDYYkM3g/2aoHz+bNNRBIGXshzZtOSu5xwfg4
X-Developer-Key: i=guyues111@gmail.com; a=ed25519;
 pk=4g/cWI3zaAWPXmamefl6B0wJdTdO2BHjA700ehnOal8=
X-Endpoint-Received: by B4 Relay for guyues111@gmail.com/20261211 with auth_id=1836
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

compute_period() returns the number of events left until the guest
counter overflows. When the low 32 bits of a counter with 32bit
overflow are 0, for example when the guest starts the counter at 0,
that is the full 32bit range, but the masked negation gives 0.

A sample period of 0 makes the perf event a counting event:
is_sampling_event() is false, so __perf_event_overflow() returns
before calling the overflow handler. The guest never sees the counter
overflow: PMOVSSET_EL0 is not set, no interrupt is raised and a
chained counter is not incremented.

Use a period of 2^32 instead. perf splits a period larger than the
hardware counter into several hardware overflows and only calls the
overflow handler once the whole period has elapsed.

64bit overflow has the same problem, but its full range does not fit
in the period, and it takes 2^64 events to get there.

Fixes: b02386eb7dac ("arm64: KVM: Add PMU overflow interrupt routing")
Signed-off-by: Yuyi Hu <guyues111@gmail.com>
---
 arch/arm64/kvm/pmu-emul.c | 16 +++++++++++++---
 1 file changed, 13 insertions(+), 3 deletions(-)

diff --git a/arch/arm64/kvm/pmu-emul.c b/arch/arm64/kvm/pmu-emul.c
index e2b28dbc0451..1368fe42da10 100644
--- a/arch/arm64/kvm/pmu-emul.c
+++ b/arch/arm64/kvm/pmu-emul.c
@@ -514,9 +514,19 @@ static u64 compute_period(struct kvm_pmc *pmc, u64 counter)
 	u64 val;
 
 	if (kvm_pmc_is_64bit(pmc) && kvm_pmc_has_64bit_overflow(pmc))
-		val = (-counter) & GENMASK(63, 0);
-	else
-		val = (-counter) & GENMASK(31, 0);
+		return (-counter) & GENMASK(63, 0);
+
+	/*
+	 * A counter whose low 32 bits are 0 overflows after the full
+	 * 32bit range. Do not return 0, which would turn the perf event
+	 * into a counting event whose overflows are never reported. perf
+	 * splits a period larger than the hardware counter into several
+	 * hardware overflows. This cannot be done for 64bit overflow,
+	 * whose full range does not fit in the period.
+	 */
+	val = (-counter) & GENMASK(31, 0);
+	if (!val)
+		val = BIT_ULL(32);
 
 	return val;
 }

-- 
2.56.1

