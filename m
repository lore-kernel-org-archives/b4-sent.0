From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Fri, 18 Dec 2026 23:00:03 +0200
Subject: [PATCH v3 1/3] KVM: x86: Bail from the WRMSR fastpath if the local
 APIC isn't in-kernel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-kvm-msr-filter-fastpath-v3-1-6ad3cd764325@ahmedabdelfattah.dev>
References: <20261218-kvm-msr-filter-fastpath-v3-0-6ad3cd764325@ahmedabdelfattah.dev>
In-Reply-To: <20261218-kvm-msr-filter-fastpath-v3-0-6ad3cd764325@ahmedabdelfattah.dev>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Alexander Graf <graf@amazon.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sashiko Bot <sashiko-bot@kernel.org>, 
 Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797627604; l=1836;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=hFITCnPXs9tlIXEzWS8EwJzSkKP3R7szKWx6I2bbAy8=;
 b=gQrCy8fzmQR+wRWFbXxgASJJDDsh6gWE6HAhAEWfAEp9PhATk2zmykiGPhhWl7vxuYiI23o0H
 Lq3U4/P8bsmDgfRgSPco4sc24Hrs9tTxeH7+HZkeSUhIXbF5pbVgQwb
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Bail from the WRMSR fastpath if the local APIC isn't emulated in-kernel,
as there is nothing for the fastpath to do without one: both MSRs that
it handles, the x2APIC ICR and MSR_IA32_TSC_DEADLINE, belong to the
local APIC.  Today only the x2APIC ICR case checks for an in-kernel
local APIC.

Without one, kvm_set_lapic_tscdeadline_msr() drops the write to
MSR_IA32_TSC_DEADLINE, but the fastpath still skips the instruction
without consulting the userspace MSR filter.  A filter that denies
writes to the MSR is thus ignored: the guest doesn't get a #GP, and a
VMM that emulates the local APIC in userspace can't intercept the write
to emulate the TSC deadline timer.

Fixes: 1a155254ff93 ("KVM: x86: Introduce MSR filtering")
Reported-by: Sashiko Bot <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/all/sashiko-outbox-277968@kernel.org
Suggested-by: Sean Christopherson <seanjc@google.com>
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 arch/x86/kvm/msrs.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/arch/x86/kvm/msrs.c b/arch/x86/kvm/msrs.c
index c58889cf36f5..ab5307682c4f 100644
--- a/arch/x86/kvm/msrs.c
+++ b/arch/x86/kvm/msrs.c
@@ -927,9 +927,13 @@ static fastpath_t __handle_fastpath_wrmsr(struct kvm_vcpu *vcpu, u32 msr, u64 da
 	if (!kvm_pmu_is_fastpath_emulation_allowed(vcpu))
 		return EXIT_FASTPATH_NONE;
 
+	/* All fastpath MSRs are contingent on an in-kernel local APIC. */
+	if (!lapic_in_kernel(vcpu))
+		return EXIT_FASTPATH_NONE;
+
 	switch (msr) {
 	case APIC_BASE_MSR + (APIC_ICR >> 4):
-		if (!lapic_in_kernel(vcpu) || !apic_x2apic_mode(vcpu->arch.apic) ||
+		if (!apic_x2apic_mode(vcpu->arch.apic) ||
 		    kvm_x2apic_icr_write_fast(vcpu->arch.apic, data))
 			return EXIT_FASTPATH_NONE;
 		break;

-- 
2.55.0

