From: Chenrui Zhang <zzhou5797@gmail.com>
Subject: [PATCH 0/2] KVM: nVMX: Expose Pause-Loop Exiting to L1 hypervisors
Date: Fri, 01 Jan 2027 22:46:00 +0100
Message-Id: <20270101-s2-send-v1-0-2622d92a7641@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBCF4VeRWWvCVNxeRSxKB2NR0kEk4t0Vy
 y/5z7lAyDMJ1NEFng4WXlxAGkfQT8aNpNgGAyaYp4ilElRCzqouM7rKdGIL0hDq1dPA5/fUtL9
 l72bqt3cO9/0A/xpct2sAAAA=
X-Change-ID: 20261228-s2-send-b4a39430d7e3
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, Thomas Gleixner <tglx@kernel.org>, 
 Ingo Molnar <mingo@redhat.com>, Borislav Petkov <bp@alien8.de>, 
 Dave Hansen <dave.hansen@linux.intel.com>, x86@kernel.org, 
 "H. Peter Anvin" <hpa@zytor.com>, Shuah Khan <shuah@kernel.org>
Cc: kvm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Chenrui Zhang <zzhou5797@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798839960; l=2708;
 i=zzhou5797@gmail.com; h=from:subject:message-id;
 bh=bHtk+Selcwf4WBoRppZ3nLjr12gjDBh+oUw69jZACQc=;
 b=qtxm85Z9GVoJjbd6vS7Q1crEC61yAxTIadJfEm1ZSXKvuimeOPykzg94JGgLrqHLqHcaTQA8n
 PtX7ongPGe1Ci0dI4EOcWvjiXbIDeT++a6N7/gSrZrdEot56EHH5t/o
X-Developer-Key: i=zzhou5797@gmail.com; a=ed25519;
 pk=lYObAy4s7Qrka8qQxVL+lip89k4vbt2ppKqA+L3XZYg=
X-Endpoint-Received: by B4 Relay for zzhou5797@gmail.com/default with auth_id=2022
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Expose Pause-Loop Exiting (PLE) to L1 hypervisors when hardware PLE is
present, so that L1 hypervisors (e.g. KVM, or any hypervisor not using
eVMCS) can detect and yield spinning L2 vCPUs under overcommit.

Patch 1 adds PLE_GAP/PLE_WINDOW to vmcs12 using existing padding (no
layout/ABI change), gates the fields on hardware PLE, takes the PLE
control solely from vmcs12, and keeps L0's adaptive PLE window updates
from clobbering L1's PLE_WINDOW in vmcs02.

Note the one user-visible change for L2 guests whose L1 does NOT enable
PLE: vmcs02 previously inherited L0's PLE control but with PLE_GAP=0
(KVM never initialized it for vmcs02), so L0's PLE never generated
VM-Exits for L2.  Dropping the inherited control loses no L0 PLE exits,
but it does change PAUSE latency on at least some CPUs.  On an
i9-13950HX, 50M PAUSE iterations in such an L2 took ~880ms with the
inherited control vs. ~3040ms without it (bare metal: ~3040ms), i.e.
L2 now gets native PAUSE latency.  Patch 1's changelog has the details.

Patch 2 adds vmx_nested_ple_test, covering 32-bit PLE_GAP/PLE_WINDOW
VMWRITE/VMREAD, PLE VM-Exits from an L2 PAUSE loop, preservation of the
fields across KVM_GET/SET_NESTED_STATE both in L1 root mode and while L2
is active, and no PAUSE VM-Exits being reflected once L1 disables PLE.

Testing (kvm-x86/next 692aec42b449, as L1 kernel in QEMU on an
i9-13950HX host; upstream KVM doesn't expose PLE to its own L1, so the
L0 used for the PLE runs carries an equivalent PLE patch):
- PLE-exposing L0: vmx_nested_ple_test SKIPs on unpatched next and
  PASSES with this series; vmx_msrs_test, vmx_apic_access_test,
  vmx_apicv_updates_test, vmx_invalid_nested_guest_state and
  vmx_preemption_timer_test PASS.
- Stock L0 (no PLE): vmx_nested_ple_test SKIPs; the above existing
  tests PASS.
- The PAUSE latency numbers above were measured on the bare-metal host
  with an ad-hoc test (not part of this series).

---
Chenrui Zhang (2):
      KVM: nVMX: Expose Pause-Loop Exiting to L1 hypervisors
      KVM: selftests: Add nested VMX Pause-Loop Exiting test

 arch/x86/kvm/vmx/nested.c                          |   7 +
 arch/x86/kvm/vmx/vmcs12.c                          |   5 +
 arch/x86/kvm/vmx/vmcs12.h                          |   6 +-
 arch/x86/kvm/vmx/vmx.c                             |   2 +-
 tools/testing/selftests/kvm/Makefile.kvm           |   1 +
 .../selftests/kvm/x86/vmx_nested_ple_test.c        | 144 +++++++++++++++++++++
 6 files changed, 163 insertions(+), 2 deletions(-)
---
base-commit: 692aec42b44998269c8c70b6160b127308bc9114
change-id: 20261228-s2-send-b4a39430d7e3

Best regards,
--  
Chenrui Zhang <zzhou5797@gmail.com>

