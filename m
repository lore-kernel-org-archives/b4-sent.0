From: Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
Date: Tue, 01 Dec 2026 08:30:10 +0000
Subject: [PATCH 1/2] KVM: arm64: vgic-v3: Don't truncate the redistributor
 region index
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-vgic-rdist-index-v1-1-1a2264239600@gmail.com>
References: <20261201-vgic-rdist-index-v1-0-1a2264239600@gmail.com>
In-Reply-To: <20261201-vgic-rdist-index-v1-0-1a2264239600@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796113813; l=1492;
 i=raffaele.tranfaglia@gmail.com; s=20261011; h=from:subject:message-id;
 bh=8lf+55TZIm4mW5j3m/ztJlxjqgiOO1p5JvNQ+39uXz0=;
 b=QDiadISJNiFz6M6ieHWJQI5UbZDANcUOu3vkWP4egUOlgya8Hm1uSDJjnzsU8ZfIHwgK9XAV3
 5xHPKG91hW8AwSzj7HxYq4PBOn+mOAfvmt7TBZ8eYgQwr1APLGPEKJd
X-Developer-Key: i=raffaele.tranfaglia@gmail.com; a=ed25519;
 pk=mweuSGNM6vguCTdqa+aiHwMXdgk70suj2wolzCp6XGM=
X-Endpoint-Received: by B4 Relay for raffaele.tranfaglia@gmail.com/20261011 with auth_id=1160
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Keep the index of a KVM_VGIC_V3_ADDR_TYPE_REDIST_REGION attribute in a
u32 instead of a u8.

The index field of the attribute is 12 bits wide, and the redistributor
region helpers take a u32 index, but kvm_vgic_addr() stores it in a u8.
Indices from 256 upwards therefore alias indices 0 to 255:

- reading the characteristics of region 256 returns those of region 0
  instead of failing with -ENOENT;
- the first region can be registered with index 256, and is then
  recorded as region 0, although the first region must use index 0;
- region 256 can never be registered, as its index is checked as 0.

This was found by an AI coding assistant during a review of the
KVM/arm64 ioctl paths.

Fixes: 04c110932225 ("KVM: arm/arm64: Implement KVM_VGIC_V3_ADDR_TYPE_REDIST_REGION")
Signed-off-by: Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
---
 arch/arm64/kvm/vgic/vgic-kvm-device.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm64/kvm/vgic/vgic-kvm-device.c b/arch/arm64/kvm/vgic/vgic-kvm-device.c
index 1c205cb1361f..8bb9508b7a64 100644
--- a/arch/arm64/kvm/vgic/vgic-kvm-device.c
+++ b/arch/arm64/kvm/vgic/vgic-kvm-device.c
@@ -149,7 +149,7 @@ static int kvm_vgic_addr(struct kvm *kvm, struct kvm_device_attr *attr, bool wri
 	case KVM_VGIC_V3_ADDR_TYPE_REDIST_REGION:
 	{
 		struct vgic_redist_region *rdreg;
-		u8 index;
+		u32 index;
 
 		r = vgic_check_type(kvm, KVM_DEV_TYPE_ARM_VGIC_V3);
 		if (r)

-- 
2.56.0

