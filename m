From: Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
Date: Tue, 15 Dec 2026 17:28:38 +0100
Subject: [PATCH 1/2] KVM: arm64: vgic-its: Clear the ITS base address if
 registration fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-vgic-its-iodev-rollback-v1-1-ebc0e005e306@gmail.com>
References: <20261215-vgic-its-iodev-rollback-v1-0-ebc0e005e306@gmail.com>
In-Reply-To: <20261215-vgic-its-iodev-rollback-v1-0-ebc0e005e306@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797352119; l=1427;
 i=raffaele.tranfaglia@gmail.com; s=20261011; h=from:subject:message-id;
 bh=mFrS3hg33qdj6fkC6hMWTkRyyaok8R+jXXMFyCM3DsY=;
 b=HXdQib/lhkgWiI1kfCPc7W8vMSiSrbw2mrjanxQkv5j624hPBMP6LgNY+HIi0MNV6xcqH56LU
 QrgX6IoechdCWi/8/+fh6cOEgpaSlWxixG1TFD+KjXbzHnnBa590xM7
X-Developer-Key: i=raffaele.tranfaglia@gmail.com; a=ed25519;
 pk=mweuSGNM6vguCTdqa+aiHwMXdgk70suj2wolzCp6XGM=
X-Endpoint-Received: by B4 Relay for raffaele.tranfaglia@gmail.com/20261011 with auth_id=1160
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reset the ITS base address to VGIC_ADDR_UNDEF when its iodev cannot be
added to the MMIO bus.

vgic_register_its_iodev() sets its->vgic_its_base before calling
kvm_io_bus_register_dev(), and leaves it set if that fails, for example
with -ENOSPC when the bus already holds the maximum number of devices.
The ITS then looks configured although nothing backs its frame on the
bus: the failed address is returned when reading the base address, the
ITS registers stay accessible through KVM_DEV_ARM_VGIC_GRP_ITS_REGS, and
any later attempt to set the base address fails with -EEXIST, so
userspace cannot retry once the bus has room again.

Fixes: 30e1b684f0af ("KVM: arm/arm64: Register ITS iodev when setting base address")
Signed-off-by: Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
---
 arch/arm64/kvm/vgic/vgic-its.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/arch/arm64/kvm/vgic/vgic-its.c b/arch/arm64/kvm/vgic/vgic-its.c
index 7e9b265b1f52..27f065946ad8 100644
--- a/arch/arm64/kvm/vgic/vgic-its.c
+++ b/arch/arm64/kvm/vgic/vgic-its.c
@@ -1897,6 +1897,8 @@ static int vgic_register_its_iodev(struct kvm *kvm, struct vgic_its *its,
 	iodev->its = its;
 	ret = kvm_io_bus_register_dev(kvm, KVM_MMIO_BUS, iodev->base_addr,
 				      KVM_VGIC_V3_ITS_SIZE, &iodev->dev);
+	if (ret)
+		its->vgic_its_base = VGIC_ADDR_UNDEF;
 out:
 	mutex_unlock(&kvm->slots_lock);
 

-- 
2.56.0

