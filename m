From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Subject: [PATCH 0/2] KVM: x86: Apply the MSR filter in the WRMSR fastpath
Date: Thu, 17 Dec 2026 12:40:13 +0200
Message-Id: <20261217-kvm-msr-filter-fastpath-v1-0-0b71a18a249b@ahmedabdelfattah.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQqDMBCE4VeRPXfBpBiwr1J6iHHUbauVbCqC+
 O7G9jR8h/k3UkSB0q3YKGIRlc+UYS4FhcFPPVjabLKldcYax69l5FEjd/JOyOM1zT4NHBpbo61
 cjSsov+eITtZf+f74W7/NEyGdOdr3A/+nrPt7AAAA
X-Change-ID: 20261216-kvm-msr-filter-fastpath-cb29ed569e3e
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Alexander Graf <graf@amazon.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797504016; l=1369;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=fcPYraHvtvmWHC6p1jSis0h9q6sl7HML8P6wLF5IgW8=;
 b=5OPq1/6KZEcNp3b3XgpFEJpyeu9SxTInkZh6i56ZSDZIqP6AIWd0ragoq3G5wExF1j3Bl5SMi
 l2FMvfK8QaJBwVZ7qNY93JlbyO05eobsGVBxBFuNth0pmMp+9vFGGlR
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The WRMSR fastpath handles MSR_IA32_TSC_DEADLINE without consulting
the userspace MSR filter, so a filter that denies writes to that MSR
has no effect.  Patch 1 makes the fastpath defer to the full WRMSR
path when the filter denies the write, patch 2 adds a testcase.

Tested on an Intel Core i7-7700HQ (Kaby Lake, no APICv), with the
patched kernel running in a KVM guest and the selftests running inside
it, i.e. with KVM on nested VMX.  The new testcase fails without patch
1, as the guest's write doesn't exit to userspace, and passes with it.

The x86 KVM selftests, built from kvm-x86/next, give the same results
with and without the series.  Also built with KVM_INTEL=m, KVM_AMD=m
and KVM_WERROR=y, plus KVM_SMM, KVM_XEN and KVM_HYPERV.  Not tested
on AMD, but the fastpath is common code.

---
Ahmed Abdelfattah (2):
      KVM: x86: Apply the userspace MSR filter in the WRMSR fastpath
      KVM: selftests: Verify the MSR filter applies to fastpath MSR writes

 arch/x86/kvm/msrs.c                                |  3 +-
 .../selftests/kvm/x86/userspace_msr_exit_test.c    | 46 ++++++++++++++++++++++
 2 files changed, 48 insertions(+), 1 deletion(-)
---
base-commit: f03e9a4f0579f53cb258933107a4788bc67c98b5
change-id: 20261216-kvm-msr-filter-fastpath-cb29ed569e3e

Best regards,
--  
Ahmed Abdelfattah <me@ahmedabdelfattah.dev>

