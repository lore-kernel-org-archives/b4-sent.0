From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Subject: [PATCH 0/3] KVM: x86: Fix emulated stores of segment selectors to
 memory
Date: Sun, 20 Dec 2026 13:04:06 +0200
Message-Id: <20261220-kvm-emulate-store-sreg-v1-0-60d4c67cf162@ahmedabdelfattah.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQ6CMBCE4Vche3YT2pQefBXjAcqAqwJmtxATw
 rtb9TLJd5h/J4MKjM7VTopNTJa5wJ0qSrd2HsHSF5OvfXTeRX5sE2Nan20GW160rGLkGr5rYh8
 QQqJyfikGef/Cl+vftnZ3pPyt0XF8AD9LQCF6AAAA
X-Change-ID: 20261216-kvm-emulate-store-sreg-0e2b56d4e44c
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Nadav Amit <nadav.amit@gmail.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797764648; l=2391;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=RPr3AyDpxomiqZnurKJJIK/8ljHKHp4KzxujayxO31g=;
 b=SH08gdYESOgkMg+62hhGp0iYryLRmVEm+aJzaPrXVftx3f5EhuSlZ2dwe6OuM4hJA+RQFi/WA
 YQ+fNsYC9e6Dh0nlq2a+FaFqR7uuBh+rvVBjyvGKtbmX0dJfDbTQ2Zx
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

KVM's emulator gets two things wrong when MOV from a segment register,
SLDT or STR stores to memory.  With REX.W, it writes eight bytes instead
of two, overwriting the six bytes after the operand.  For SLDT and STR,
it also reads the destination first, so a two-byte destination at the
end of a page, with the next page not present, gets a #PF that the CPU
doesn't raise.  Patch 1 fixes the store size, patch 2 drops the read,
patch 3 adds a test that compares each emulated instruction with the
CPU's.

A guest gets these instructions emulated when KVM emulates UMIP on an
Intel CPU without it (SLDT, STR), when the destination is MMIO or a
write-protected page, or with the forced emulation prefix.  Found by
inspection.

Tested on an Intel Core i7-7700HQ (Kaby Lake, no APICv, no UMIP), with
the patched kernel running in a KVM guest and the tests running inside
it, i.e. with KVM on nested VMX.  The new test needs
kvm.force_emulation_prefix=1.  Without the series, and with only patch
1, it fails on the SLDT at the end of a page ("Wanted no exception for
OSZ32 SLDT, got 14").  With only patch 2, it fails on the REX.W MOV to
memory ("Wanted 0xffffffffffff0010 for OSZ64 MOV_ES, got 0x10").  It
passes with both.

The x86 KVM selftests, built from kvm-x86/next, and kvm-unit-tests (with
kvm.force_emulation_prefix=1) give the same results with and without the
series.  On this setup, vmx_preemption_timer_test and kvm-unit-tests'
vmx fail intermittently and vmx_vmcs_shadow_test times out, with and
without the series.  Also built with KVM_INTEL=m, KVM_AMD=m and
KVM_WERROR=y, plus KVM_SMM, KVM_XEN and KVM_HYPERV.  Not tested on AMD,
but the emulator is common code.

---
Ahmed Abdelfattah (3):
      KVM: x86: Store 16 bits for MOV/SLDT/STR to memory, even with REX.W
      KVM: x86: Don't read the destination of SLDT and STR
      KVM: selftests: Test emulated MOV from a segment register, SLDT and STR

 arch/x86/kvm/emulate.c                            |   6 +-
 tools/testing/selftests/kvm/Makefile.kvm          |   1 +
 tools/testing/selftests/kvm/x86/store_sreg_test.c | 119 ++++++++++++++++++++++
 3 files changed, 123 insertions(+), 3 deletions(-)
---
base-commit: f03e9a4f0579f53cb258933107a4788bc67c98b5
change-id: 20261216-kvm-emulate-store-sreg-0e2b56d4e44c

Best regards,
--  
Ahmed Abdelfattah <me@ahmedabdelfattah.dev>

