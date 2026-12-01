From: Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
Subject: [PATCH 0/2] KVM: arm64: vgic-v3: Fix redistributor region indices
 above 255
Date: Tue, 01 Dec 2026 08:30:09 +0000
Message-Id: <20261201-vgic-rdist-index-v1-0-1a2264239600@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMPQqEMBBA4avI1A4k8Ze9imyhyahjEZeMK0Lw7
 kYtv+K9CEKBSeCTRQi0s/DqE3SegZ17PxGySwajTK2N0rhPbDE4lg3ZOzqwKIembJtK9VpByn6
 BRj6eZfd9Lf9hIbvdHzjPC6SRw590AAAA
X-Change-ID: 20261201-vgic-rdist-index-34b748750a10
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>, 
 Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, Eric Auger <eric.auger@redhat.com>, 
 Christoffer Dall <christoffer.dall@arm.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, 
 Sean Christopherson <seanjc@google.com>, Shuah Khan <shuah@kernel.org>
Cc: linux-arm-kernel@lists.infradead.org, kvmarm@lists.linux.dev, 
 linux-kernel@vger.kernel.org, kvm@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, 
 Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796113813; l=1366;
 i=raffaele.tranfaglia@gmail.com; s=20261011; h=from:subject:message-id;
 bh=DTptzrbegRAMjr3R7ZpDuXtAgCMA0+3Po8kieSZbywY=;
 b=lqsoFWZtpTtipnaeo0QA6p5VPhQvSE+u/4ytVbhH5JDcSqzrlPqWlpARtxCuN3rm2zweqSPXg
 SXUFHbdAw8dCcjLhMWiibpmXmD9pyVcTJeEQ1tD+EyIae4R/guAJbup
X-Developer-Key: i=raffaele.tranfaglia@gmail.com; a=ed25519;
 pk=mweuSGNM6vguCTdqa+aiHwMXdgk70suj2wolzCp6XGM=
X-Endpoint-Received: by B4 Relay for raffaele.tranfaglia@gmail.com/20261011 with auth_id=1160
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The index field of KVM_VGIC_V3_ADDR_TYPE_REDIST_REGION is 12 bits wide,
but kvm_vgic_addr() keeps it in a u8, so indices from 256 upwards alias
indices 0 to 255. Reading region 256 returns region 0, the first region
can be registered with index 256, and region 256 can never be
registered.

Patch 1 keeps the index in a u32, the type the redistributor region
helpers already take.
Patch 2 extends the vgic_init selftest to cover index 256, which fails
without patch 1.

vgic_init passes with KVM in VHE and nVHE mode, in an arm64 guest of
QEMU TCG with virtualization=on and GICv3. It is not tested on
hardware, in protected mode, or with GICv2.

An AI coding assistant found this while reviewing the KVM/arm64 ioctl
paths with me, and helped me prepare these patches. I reviewed and
tested them myself.

---
Raffaele Tranfaglia (2):
      KVM: arm64: vgic-v3: Don't truncate the redistributor region index
      KVM: arm64: selftests: Test redistributor region indices above 255

 arch/arm64/kvm/vgic/vgic-kvm-device.c         |  2 +-
 tools/testing/selftests/kvm/arm64/vgic_init.c | 13 +++++++++++++
 2 files changed, 14 insertions(+), 1 deletion(-)
---
base-commit: aebb7274476403040d582c61478df8f4a7bf9cd3
change-id: 20261201-vgic-rdist-index-34b748750a10

Best regards,
--  
Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>

