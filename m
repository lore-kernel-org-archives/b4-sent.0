From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Thu, 17 Dec 2026 12:40:14 +0200
Subject: [PATCH 1/2] KVM: x86: Apply the userspace MSR filter in the WRMSR
 fastpath
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-kvm-msr-filter-fastpath-v1-1-0b71a18a249b@ahmedabdelfattah.dev>
References: <20261217-kvm-msr-filter-fastpath-v1-0-0b71a18a249b@ahmedabdelfattah.dev>
In-Reply-To: <20261217-kvm-msr-filter-fastpath-v1-0-0b71a18a249b@ahmedabdelfattah.dev>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Alexander Graf <graf@amazon.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797504016; l=1311;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=axR5cIRBef/0OEeMlp+M04STgGSf7rSB8+KDTx5yW3w=;
 b=zeoL3X33/D4y4zaIeuWszEn3GPCEKjt2C3uZzt2D7jp1mLlvSRNlk81mcR8laa3Sdv6nixj9K
 eZ1e+sMfdHAC/qOR0QixglZwMGEQeQd/IBZU4tLhrxhU/+2wa+AmTnZ
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Check the userspace MSR filter in __handle_fastpath_wrmsr() and leave the
fastpath if the filter denies the write, so that the full WRMSR path
handles it and applies the filter.

The fastpath handles writes to the x2APIC ICR and to MSR_IA32_TSC_DEADLINE
without consulting the filter.  x2APIC MSRs can't be filtered, but
MSR_IA32_TSC_DEADLINE can: if userspace denies writes to it with
KVM_X86_SET_MSR_FILTER, a guest WRMSR still arms the TSC deadline timer,
instead of exiting to userspace with KVM_MSR_EXIT_REASON_FILTER or
injecting #GP.

Fixes: 1a155254ff93 ("KVM: x86: Introduce MSR filtering")
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 arch/x86/kvm/msrs.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/arch/x86/kvm/msrs.c b/arch/x86/kvm/msrs.c
index c58889cf36f5..a66632c4753a 100644
--- a/arch/x86/kvm/msrs.c
+++ b/arch/x86/kvm/msrs.c
@@ -924,7 +924,8 @@ EXPORT_SYMBOL_FOR_KVM_INTERNAL(kvm_emulate_msr_write);
 
 static fastpath_t __handle_fastpath_wrmsr(struct kvm_vcpu *vcpu, u32 msr, u64 data)
 {
-	if (!kvm_pmu_is_fastpath_emulation_allowed(vcpu))
+	if (!kvm_pmu_is_fastpath_emulation_allowed(vcpu) ||
+	    !kvm_msr_allowed(vcpu, msr, KVM_MSR_FILTER_WRITE))
 		return EXIT_FASTPATH_NONE;
 
 	switch (msr) {

-- 
2.55.0

