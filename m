From: Xuheng Li <xuheng@cs.columbia.edu>
Subject: [PATCH v2 0/2] KVM: arm64: vgic-v3: Fix the emulated active
 priority for non-default BPRs
Date: Sun, 06 Dec 2026 21:23:49 +0000
Message-Id: <20261206-vgic-v3-active-priority-v2-0-5319af0896d2@cs.columbia.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNSw6CQBAFr0J6bRN6+CiuvIdhAU0LnahDZmAiI
 dzdkQu4rEpevQ28OBUP12QDJ0G92ncEc0qAx/Y9CGofGUxmKjJZgWFQxpBjy7MGwcmpdTqvWOY
 Z5WXFXU0FxPXk5KGfo3xvIo/qZ+vW4yjQz/5vBkLCmqWky9mYguXGPmX7XF6dtqn0CzT7vn8B8
 0WDScQAAAA=
X-Change-ID: 20261204-vgic-v3-active-priority-5301356cb914
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>, 
 Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, Eric Auger <eric.auger@redhat.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, 
 Sean Christopherson <seanjc@google.com>, Shuah Khan <shuah@kernel.org>
Cc: linux-arm-kernel@lists.infradead.org, kvmarm@lists.linux.dev, 
 kvm@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 Xuheng Li <xuheng@cs.columbia.edu>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796592248; l=1518;
 i=xuheng@cs.columbia.edu; s=20261028; h=from:subject:message-id;
 bh=ZR0lCDz5FlOG2i7REgR4iuTpQ/QxriDAE5z8bVp2Zbc=;
 b=LXYDuEM3YrAa38O/TOihC0Ae1UBgBxhjHPug7/Dy7BaHMwN4T1PHaGiZ+1rz5X9UDPCdYPVFM
 PrW86tzJG8aB2yX5Mghj6FxNDKXLMfJJbeYBRjmNeVDGy0ktAhSU2ZD
X-Developer-Key: i=xuheng@cs.columbia.edu; a=ed25519;
 pk=L1HVV+goqxYmEMO/OXakL6uf9isSpgk2QrLlFqyZ2Qs=
X-Endpoint-Received: by B4 Relay for xuheng@cs.columbia.edu/20261028 with auth_id=1349
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When KVM emulates the GICv3 CPU interface, acknowledging an interrupt
with a non-default binary point sets the wrong active priority bit.
Patch 1 fixes it, and patch 2 adds a vgic_irq test for it, as Marc
asked.

Tested with vgic_irq:
- QEMU with kvm-arm.vgic_v3_group1_trap=1: the new test fails without
  patch 1 and passes with it.
- AWS c6g.metal (GIC-600) with a stock 7.0 kernel: it passes without
  the trap, and fails with kvm-arm.vgic_v3_group1_trap=1.
QEMU's GICv3 model has the same bug (since v2.9, still in v10.2), so
under QEMU the new test also fails without the trap.

The patches were drafted with an AI assistant (Claude) and reviewed by
me.

Changes in v2:
- Also fix the preemption and EOI checks, which v1 left inconsistent.
- Add a vgic_irq test (Marc).
- Move the note on AI assistance out of the commit message.
- Link to v1: https://lore.kernel.org/r/20261204-vgic-v3-active-priority-v1-1-9ce5187224ce@cs.columbia.edu

---
Xuheng Li (2):
      KVM: arm64: vgic-v3: Use the minimal BPR for the emulated active priority
      KVM: arm64: selftests: Test non-default binary points in vgic_irq

 arch/arm64/kvm/hyp/vgic-v3-sr.c              | 36 ++++++-----
 tools/testing/selftests/kvm/arm64/vgic_irq.c | 89 ++++++++++++++++++++++++++++
 2 files changed, 111 insertions(+), 14 deletions(-)
---
base-commit: 007722b8211f7b34fdf21b1e6a9c32497633ea29
change-id: 20261204-vgic-v3-active-priority-5301356cb914

Best regards,
-- 
Xuheng Li <xuheng@cs.columbia.edu>

