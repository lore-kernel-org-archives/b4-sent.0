From: Yuyi Hu <guyues111@gmail.com>
Date: Fri, 11 Dec 2026 18:41:30 +0900
Subject: [PATCH 2/2] KVM: arm64: PMU: Include the saved counter value in
 the overflow period
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-pmu-overflow-period-v1-2-2e2438774a54@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796982096; l=2772;
 i=guyues111@gmail.com; s=20261211; h=from:subject:message-id;
 bh=xMWkB1o448bJryDbW6m3S4SOs6APy+C8jLOO1ClkrYM=;
 b=NzaCT1pJqvoWFdbSjp2v4DKhZN/TVpuugk9uf3yWisYyFz3fuJ/UgtZ72Fr68ClnDvmrFPzVS
 Lvyo2A6tlIXANZdqeoWvD9zrAzFEuzuKFgghsovHjOZqLdmcuhQxyGK
X-Developer-Key: i=guyues111@gmail.com; a=ed25519;
 pk=4g/cWI3zaAWPXmamefl6B0wJdTdO2BHjA700ehnOal8=
X-Endpoint-Received: by B4 Relay for guyues111@gmail.com/20261211 with auth_id=1836
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On overflow, kvm_pmu_perf_overflow() resets the sample period to the
number of events left until the guest counter overflows again, but
computes it from the perf event count alone. The guest counter is the
value saved in the counter register when the perf event was created
plus the event count, as in kvm_pmu_get_pmc_value(). The register
keeps that value while the event exists, since a guest write to the
counter releases the event and creates a new one.

Ignoring the saved value is only correct for a counter that started at
0. A counter that started at R takes its first overflow when it wraps,
with an event count of 2^32 - R. The next period is then R instead of
2^32, so the second overflow is reported when the counter reaches R
again, before it has wrapped, and a chained counter is incremented
early. From then on, overflows are reported each time the counter
passes R.

For example, a guest that starts a 32bit CPU_CYCLES counter at
0x80000000 and lets it run sees the second overflow when the counter
reads 0x80000000 again, 2^31 cycles before it wraps.

Add the saved register value to the event count. Read the register
directly: kvm_pmu_get_pmc_value() calls perf_event_read_value(), which
may sleep, and the overflow handler may run in NMI context.

Fixes: 8c3252c06516 ("KVM: arm64: pmu: Reset sample period on overflow handling")
Signed-off-by: Yuyi Hu <guyues111@gmail.com>
---
 arch/arm64/kvm/pmu-emul.c | 13 +++++++++----
 1 file changed, 9 insertions(+), 4 deletions(-)

diff --git a/arch/arm64/kvm/pmu-emul.c b/arch/arm64/kvm/pmu-emul.c
index 1368fe42da10..4a7addb89e6f 100644
--- a/arch/arm64/kvm/pmu-emul.c
+++ b/arch/arm64/kvm/pmu-emul.c
@@ -542,15 +542,20 @@ static void kvm_pmu_perf_overflow(struct perf_event *perf_event,
 	struct arm_pmu *cpu_pmu = to_arm_pmu(perf_event->pmu);
 	struct kvm_vcpu *vcpu = kvm_pmc_to_vcpu(pmc);
 	int idx = pmc->idx;
-	u64 period;
+	u64 counter, period;
 
 	cpu_pmu->pmu.stop(perf_event, PERF_EF_UPDATE);
 
 	/*
-	 * Reset the sample period to the architectural limit,
-	 * i.e. the point where the counter overflows.
+	 * Reset the sample period to the architectural limit, i.e. the
+	 * point where the counter overflows again. The counter value is
+	 * the saved register value plus the perf event count, as in
+	 * kvm_pmu_get_pmc_value(). That helper cannot be used here: it
+	 * may sleep, and this may run in NMI context.
 	 */
-	period = compute_period(pmc, local64_read(&perf_event->count));
+	counter = __vcpu_sys_reg(vcpu, counter_index_to_reg(idx)) +
+		  local64_read(&perf_event->count);
+	period = compute_period(pmc, counter);
 
 	local64_set(&perf_event->hw.period_left, 0);
 	perf_event->attr.sample_period = period;

-- 
2.56.1

