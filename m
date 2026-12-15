From: Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
Subject: [PATCH 0/2] KVM: arm64: vgic-its: Fix ITS base address after a
 failed registration
Date: Tue, 15 Dec 2026 17:28:37 +0100
Message-Id: <20261215-vgic-its-iodev-rollback-v1-0-ebc0e005e306@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBG4auUWTvQBBTqVcTFJPlbR0sjmRqE0
 rsbdfkt3tvIUBRG526jgqqmeWlwh47iTZYJrKmZfO9Pzrsj10kj62qsOaFyyfMcJD54gCRJkH4
 cArX6WTDq+3e+XP+2V7gjrt8d7fsHTOfb1nsAAAA=
X-Change-ID: 20261215-vgic-its-iodev-rollback-9eadadea0f9b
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
 Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797352119; l=1628;
 i=raffaele.tranfaglia@gmail.com; s=20261011; h=from:subject:message-id;
 bh=rVs2ViJiKGcfNNQ8F7MGhg0w0BPrc9ABRpvlq4Ou5Po=;
 b=WGVINOIa42G8TKzOTlr7YkSHy2CFGlcIIPErn6o6Km32Nzbrj4n+L7Mk75wmuTy+T8cKa6i/X
 t40lbbBIMiwA/AIIFUyw16wTWn5V1Jopf504b/gRV2wwXUP0Bhmb3FC
X-Developer-Key: i=raffaele.tranfaglia@gmail.com; a=ed25519;
 pk=mweuSGNM6vguCTdqa+aiHwMXdgk70suj2wolzCp6XGM=
X-Endpoint-Received: by B4 Relay for raffaele.tranfaglia@gmail.com/20261011 with auth_id=1160
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vgic_register_its_iodev() records the ITS base address before it
registers the ITS frame on the MMIO bus, and does not undo it if the
registration fails, for example with -ENOSPC on a full bus. The ITS is
then left with a base address but no device on the bus: reading the
address returns it, the ITS registers stay accessible, and every later
attempt to set the address fails with -EEXIST, so a VMM cannot retry.

Patch 1 resets the base address to VGIC_ADDR_UNDEF when the
registration fails.
Patch 2 extends the vgic_init selftest to fill the MMIO bus with
coalesced MMIO zones, check that a failed ITS registration leaves the
address unset, and check that it can be set once there is room again.
It fails without patch 1.

vgic_init passes with KVM in VHE and nVHE mode, in an arm64 guest of
QEMU TCG with virtualization=on and GICv3. It is not tested on
hardware or in protected mode.

An AI coding assistant found this while reviewing the KVM/arm64 ioctl
paths with me, and helped me prepare these patches. I reviewed and
tested them myself.

---
Raffaele Tranfaglia (2):
      KVM: arm64: vgic-its: Clear the ITS base address if registration fails
      KVM: arm64: selftests: Test ITS base address retry after a full MMIO bus

 arch/arm64/kvm/vgic/vgic-its.c                |  2 +
 tools/testing/selftests/kvm/arm64/vgic_init.c | 68 +++++++++++++++++++++++++++
 2 files changed, 70 insertions(+)
---
base-commit: aebb7274476403040d582c61478df8f4a7bf9cd3
change-id: 20261215-vgic-its-iodev-rollback-9eadadea0f9b

Best regards,
--  
Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>

