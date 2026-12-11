From: Yuyi Hu <guyues111@gmail.com>
Subject: [PATCH 0/2] KVM: arm64: PMU: Fix the sample period for guest
 counter overflows
Date: Fri, 11 Dec 2026 18:41:28 +0900
Message-Id: <20261211-pmu-overflow-period-v1-0-2e2438774a54@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB1wplLFq5QujBl1pDUhqbYg3
 t1Yl2/x/wZRgkqEJtsgyKpR3ZxAeQbd2M6DoNpk4ILvxETo3wu6VUL/cl/0KXYWrbm1XJmaLZW
 QSh+k19//+nhejouZpPucK9j3AxKuLZB3AAAA
X-Change-ID: 20261211-pmu-overflow-period-db3a27b82d14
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796982096; l=3156;
 i=guyues111@gmail.com; s=20261211; h=from:subject:message-id;
 bh=QrGWWl0zok/npm2bigxcK9a4lQJQ1RSqOYpq6lKKThc=;
 b=qVyURrSxybYaJ0xOJijFOxr6FFNVQOuNWTIZjUjjYfNHomq1T11pkxcIzK257Dl5OYk8lnNsM
 XhGNPSLv4DHCcNCK48HTjwMaSVE+gI1PASMmmXUkXpOGV7xdHAyFslW
X-Developer-Key: i=guyues111@gmail.com; a=ed25519;
 pk=4g/cWI3zaAWPXmamefl6B0wJdTdO2BHjA700ehnOal8=
X-Endpoint-Received: by B4 Relay for guyues111@gmail.com/20261211 with auth_id=1836
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

KVM backs each guest PMU counter with a host perf event whose sample
period is the number of events left until the guest counter overflows.
That period is wrong in two cases:

- For a counter with 32bit overflow whose low 32 bits are 0,
  compute_period() returns 0. A perf event with a zero sample period
  is a counting event, and perf never calls KVM's overflow handler for
  it, so the guest never sees the overflow.

- On overflow, kvm_pmu_perf_overflow() computes the next period from
  the perf event count alone, without the value the counter had when
  the event was created. Unless the counter started at 0, the next
  overflow is reported before the counter wraps.

Patch 1 makes compute_period() return 2^32 instead of 0, and patch 2
adds the saved counter value. Patch 1 comes first: with patch 2 alone,
an overflow handled exactly on the wrap would see a counter whose low
32 bits are 0 and get a zero period.

Testing
-------

Tested on an arm64 server with PMUv3p5, so the guest counters are
64bit, and with the PMU interrupt delivered as an NMI. The guest counts
CPU cycles on event counter 0 with PMCR_EL0.LP == 0, chains counter 1
to it, and polls PMOVSSET_EL0 with interrupts off:

  case                     v7.4-rc3                  v7.4-rc3 + series
  start at 0x80000000,     2nd overflow reported     both on wrap (5/5)
  take two overflows       at ~0x80000000, before
                           the wrap (6/6)
  start at 0               overflow never            on wrap (5/5)
                           reported (6/6)

vpmu_counter_access passes on both kernels.

Tracing kvm_pmu_perf_overflow() and armpmu_event_set_period() on
v7.4-rc3 shows the cause. For the counter started at 0x80000000, the
first overflow arrives with an event count of 0x80000053 and resets
sample_period to 0x7fffffad (-count) instead of 0xffffffad. For the
counter started at 0, the event is created with a sample period of 0,
arm_pmu programs it as a counting event, and kvm_pmu_perf_overflow() is
never called while the count goes past 2^32.

The guest test is not part of this series: it needs about 2^32 guest
cycles per case and relies on polling. Fuad's pending overflow test in
vpmu_counter_access [1] rewrites the counter before each overflow, so
it does not cover this case. I can extend that test once it lands, or
post the standalone one if preferred.

An LLM coding assistant was used during the investigation and to help
draft the patches, reproducer and commit messages. I reviewed
and revised all of it, and ran the tests above on real hardware.

[1] https://lore.kernel.org/r/20261204104911.2797512-1-fuad.tabba@linux.dev

---
Yuyi Hu (2):
      KVM: arm64: PMU: Never use a zero sample period for 32bit overflow
      KVM: arm64: PMU: Include the saved counter value in the overflow period

 arch/arm64/kvm/pmu-emul.c | 29 ++++++++++++++++++++++-------
 1 file changed, 22 insertions(+), 7 deletions(-)
---
base-commit: aebb7274476403040d582c61478df8f4a7bf9cd3
change-id: 20261211-pmu-overflow-period-db3a27b82d14

Best regards,
--  
Yuyi Hu <guyues111@gmail.com>

