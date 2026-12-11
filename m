From: Minhang Zhang <sesame_h@qq.com>
Date: Fri, 11 Dec 2026 14:32:27 +0800
Subject: [PATCH v4 1/3] KVM: arm64: Mandate CONFIG_ARM64_RAS_EXTN for KVM
 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-kvmarm-resend-v2-20261208-v4-1-a0e7d79a6ac0@qq.com>
References: <20261211-kvmarm-resend-v2-20261208-v4-0-a0e7d79a6ac0@qq.com>
In-Reply-To: <20261211-kvmarm-resend-v2-20261208-v4-0-a0e7d79a6ac0@qq.com>
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>, 
 Cornelia Huck <cohuck@redhat.com>
Cc: Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, James Morse <james.morse@arm.com>, 
 Ben Horgan <ben.horgan@arm.com>, linux-arm-kernel@lists.infradead.org, 
 kvmarm@lists.linux.dev, stable@vger.kernel.org, 
 Minhang Zhang <zhangminhang@kylinos.cn>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796970749; l=1276;
 i=sesame_h@qq.com; s=20261208-kvmarm-qq; h=from:subject:message-id;
 bh=r0vH21d9kL3/hX1isUlmCknwo2eDn35wSem7eJzs818=;
 b=UPN28zH6pcRgycLTX+KPgUn36KCT2LcEOcaDAHZsaxmHwBI0kNdM939LJM39+kqkun+huj1mF
 uHTHf+93ug+DVxl7jKgxBJywDFnzh8PXvcdGX/uZQ42DcAx8v1UbJSl
X-Developer-Key: i=sesame_h@qq.com; a=ed25519;
 pk=3LJtvnpnyAoAfSPUlwnVpl5KvsgRTVX/LO+lD7i9MMU=
X-Endpoint-Received: by B4 Relay for sesame_h@qq.com/20261208-kvmarm-qq with auth_id=1795
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Marc Zyngier <maz@kernel.org>

When running on HW that supports FEAT_RAS without in-kernel support for
it, we end-up in the weird situation where some registers need to be
trapped because the guest cannot be shown any of the FEAT_RAS registers,
but the kernel doesn't know how to do that since CONFIG_ARM64_RAS_EXTN
is not selected. Bad emulation and side channels follow.

Rather than going after each and every register and complicate the code
to deal with this nonsense, mandate CONFIG_ARM64_RAS_EXTN when KVM is
enabled. Snowflakes that can't stomach the added kernel code can disable
KVM altogether, and I get some peace of mind.

Reported-by: Minhang Zhang <zhangminhang@kylinos.cn>
Signed-off-by: Marc Zyngier <maz@kernel.org>
Signed-off-by: Minhang Zhang <zhangminhang@kylinos.cn>
Cc: stable@vger.kernel.org
---
 arch/arm64/kvm/Kconfig | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/kvm/Kconfig b/arch/arm64/kvm/Kconfig
index cecea0820e52..ed574d42700d 100644
--- a/arch/arm64/kvm/Kconfig
+++ b/arch/arm64/kvm/Kconfig
@@ -34,6 +34,7 @@ menuconfig KVM
 	select GUEST_PERF_EVENTS if PERF_EVENTS
 	select KVM_GUEST_MEMFD
 	select KVM_GENERIC_PRE_FAULT_MEMORY
+	select ARM64_RAS_EXTN
 	help
 	  Support hosting virtualized guest machines.
 

-- 
2.25.1

