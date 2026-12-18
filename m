From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Subject: [PATCH v3 0/3] KVM: x86: Define when MSR_IA32_TSC_DEADLINE can be
 filtered
Date: Fri, 18 Dec 2026 23:00:02 +0200
Message-Id: <20261218-kvm-msr-filter-fastpath-v3-0-6ad3cd764325@ahmedabdelfattah.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQrCMBBFryJZO9KJtrWuvIe4mCRTE7VVkhgU6
 d1NK4KbroYHf957i8DecRC7xVt4Ti64W59hvVwIbak/MTiTWchCViixgkvqoAseWneNnA+FeKd
 oQSvZsCmrhtcs8vfdc+uek/lw/HJ4qDPrOOrGhXUh3vxrSiccd79KPVtJCAUUqkbCLclNo/ZkO
 zakDF9bipHsynASYzDJf+V2XikBQZe1QdLZbHBGOQzDB20NCWwuAQAA
X-Change-ID: 20261216-kvm-msr-filter-fastpath-cb29ed569e3e
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Alexander Graf <graf@amazon.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sashiko Bot <sashiko-bot@kernel.org>, 
 Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797627604; l=3702;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=K6poBXFLjEUGENNqWEl/edxeCoR2CWIywenK+GQreJw=;
 b=724lGx1ZraeNP/0yceweIunn32F5/oxiR3Vzr7heVl6wmLd3POxKPjxWibFgxQ0N2LwsnrHWH
 glBtWWetyY3Ddedp9WEnRX6iwGmCh8k1MltbOiOcC69lZ9tX9XA5lQK
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

KVM handles guest writes to MSR_IA32_TSC_DEADLINE in the WRMSR fastpath,
which doesn't consult the userspace MSR filter, so a filter that denies
writes to the MSR is ignored.

Per Sean's feedback on v1 [1], don't check the filter in the fastpath,
and instead document that the MSR can't be filtered if the local APIC is
in-kernel and TSC deadline mode is advertised to the guest (patch 3,
the patch from v2).

Sashiko pointed out [2] that the fastpath ignores the filter outside of
that configuration as well, where KVM drops the write: with a userspace
local APIC, and when TSC deadline mode isn't advertised.  Patch 1 is
Sean's fix for the former [3], with the comment touched up, and patch 2
handles the latter.

Sean, patch 2 is the one thing here that you didn't ask for.  If you'd
rather not check guest CPUID in the fastpath, the alternative is to drop
it along with the "TSC deadline mode is advertised" condition in patch 3.

Tested on an Intel Core i7-7700HQ (Kaby Lake, no APICv), with the
patched kernel running in a KVM guest and the tests running inside it,
i.e. with KVM on nested VMX.  A throwaway selftest that denies writes to
MSR_IA32_TSC_DEADLINE, with and without KVM_MSR_EXIT_REASON_FILTER, and
has the guest write the MSR, shows whether the filter is honored:

  local APIC   TSC deadline      base   patch 1   patches 1+2
  userspace    not advertised    no     yes       yes
  userspace    advertised        no     yes       yes
  in-kernel    not advertised    no     no        yes
  in-kernel    advertised        no     no        no

I left the test out, as the selftests library always creates an
in-kernel irqchip for x86 VMs.  I can add a way around that and send the
test if you want it.

The x86 KVM selftests, built from kvm-x86/next, and kvm-unit-tests (with
kvm.force_emulation_prefix=1) give the same results with and without the
series.  On this setup, vmx_preemption_timer_test and kvm-unit-tests'
vmx fail intermittently and vmx_vmcs_shadow_test times out, with and
without the series.  Also built with KVM_INTEL=m, KVM_AMD=m and
KVM_WERROR=y, plus KVM_SMM, KVM_XEN and KVM_HYPERV.  Not tested on AMD,
but the fastpath is common code.

[1] https://lore.kernel.org/all/ayPosHeWqK0erOzy@seanjc-mac.roam.internal
[2] https://lore.kernel.org/all/sashiko-outbox-277968@kernel.org
[3] https://lore.kernel.org/all/ayVQ5YckJPW_ubAT@seanjc-mac.roam.internal

---
Changes in v3:
- Bail from the WRMSR fastpath if the local APIC isn't in-kernel (new
  patch 1, from Sean). [Sashiko]
- Handle TSC deadline writes in the fastpath only if TSC deadline mode
  is advertised to the guest (new patch 2). [Sashiko]
- Adjust the changelog of the documentation patch to the above.
- Link to v2: https://patch.msgid.link/20261218-kvm-msr-filter-fastpath-v2-1-c57d1ac0b7d1@ahmedabdelfattah.dev

Changes in v2:
- Drop the fastpath change and its selftest, and document the
  restriction instead, as suggested by Sean.
- Link to v1: https://patch.msgid.link/20261217-kvm-msr-filter-fastpath-v1-0-0b71a18a249b@ahmedabdelfattah.dev

---
Ahmed Abdelfattah (3):
      KVM: x86: Bail from the WRMSR fastpath if the local APIC isn't in-kernel
      KVM: x86: Handle TSC deadline writes in the fastpath only if advertised
      KVM: x86: Document that MSR_IA32_TSC_DEADLINE can't always be filtered

 Documentation/virt/kvm/api.rst | 4 ++++
 arch/x86/kvm/msrs.c            | 9 ++++++++-
 2 files changed, 12 insertions(+), 1 deletion(-)
---
base-commit: f03e9a4f0579f53cb258933107a4788bc67c98b5
change-id: 20261216-kvm-msr-filter-fastpath-cb29ed569e3e

Best regards,
--  
Ahmed Abdelfattah <me@ahmedabdelfattah.dev>

