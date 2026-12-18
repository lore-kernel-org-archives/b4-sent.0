From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Fri, 18 Dec 2026 23:00:04 +0200
Subject: [PATCH v3 2/3] KVM: x86: Handle TSC deadline writes in the
 fastpath only if advertised
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-kvm-msr-filter-fastpath-v3-2-6ad3cd764325@ahmedabdelfattah.dev>
References: <20261218-kvm-msr-filter-fastpath-v3-0-6ad3cd764325@ahmedabdelfattah.dev>
In-Reply-To: <20261218-kvm-msr-filter-fastpath-v3-0-6ad3cd764325@ahmedabdelfattah.dev>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Alexander Graf <graf@amazon.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sashiko Bot <sashiko-bot@kernel.org>, 
 Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797627604; l=1446;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=z3Yl1nKLHIek7Mvn6DOuocSACFhco602jCTH+iBShKw=;
 b=fRLz9jukYTVspe1hvsf+1n1jkm+Iwxp7sVMYbV4ILWGfcZDM1ICs1YZqlrfbuALUo6J2I6WNB
 1M5dLw8aX1TDGyE8A+GcRWCRlKZVQqKmOm+Mz9lt4/bpzq6e3JCJarC
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Bail from the WRMSR fastpath on a write to MSR_IA32_TSC_DEADLINE if TSC
deadline mode isn't advertised to the guest.  KVM allows the local APIC
timer to be in TSC deadline mode only if the mode is advertised, and
kvm_set_lapic_tscdeadline_msr() drops the write in any other mode, so
there is nothing for the fastpath to speed up.

The fastpath doesn't consult the userspace MSR filter, whereas the full
WRMSR path does.  A filter that denies writes to MSR_IA32_TSC_DEADLINE,
e.g. so that the guest gets a #GP for an MSR that isn't advertised to
it, is thus ignored for a write that is handled in the fastpath.

Fixes: 1a155254ff93 ("KVM: x86: Introduce MSR filtering")
Reported-by: Sashiko Bot <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/all/sashiko-outbox-277968@kernel.org
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 arch/x86/kvm/msrs.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/arch/x86/kvm/msrs.c b/arch/x86/kvm/msrs.c
index ab5307682c4f..d11bb8c235d4 100644
--- a/arch/x86/kvm/msrs.c
+++ b/arch/x86/kvm/msrs.c
@@ -938,6 +938,9 @@ static fastpath_t __handle_fastpath_wrmsr(struct kvm_vcpu *vcpu, u32 msr, u64 da
 			return EXIT_FASTPATH_NONE;
 		break;
 	case MSR_IA32_TSC_DEADLINE:
+		if (!guest_cpu_cap_has(vcpu, X86_FEATURE_TSC_DEADLINE_TIMER))
+			return EXIT_FASTPATH_NONE;
+
 		kvm_set_lapic_tscdeadline_msr(vcpu, data);
 		break;
 	default:

-- 
2.55.0

