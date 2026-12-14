From: Minhang Zhang <sesame_h@qq.com>
Date: Mon, 14 Dec 2026 17:22:36 +0800
Subject: [PATCH v5 1/3] KVM: arm64: Mandate CONFIG_ARM64_RAS_EXTN for KVM
 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-kvmarm-resend-v2-20261208-v5-1-1c651d25174b@qq.com>
References: <20261214-kvmarm-resend-v2-20261208-v5-0-1c651d25174b@qq.com>
In-Reply-To: <20261214-kvmarm-resend-v2-20261208-v5-0-1c651d25174b@qq.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797240159; l=1557;
 i=sesame_h@qq.com; s=20261208-kvmarm-qq; h=from:subject:message-id;
 bh=A9bYWuLzzteXRQ9OtGgi7jLr3v2reo64eNpBbI7vQRA=;
 b=1fjt6DMrZ0XNyw7oQq/C0oeM48EH2oGyWmAiZ+Cot2YbRrPd7k06RBMij5mY1W3BQ+BztGygU
 v7sWCsFIeowD6fVYn2R6VBZvzgm8c9SxGOabSxaPSY2MLoUxmlgyoB4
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

Fixes: 558daf693e0c ("KVM: arm64: Emulate RAS error registers and set HCR_EL2's TERR & TEA")
Reported-by: Minhang Zhang <zhangminhang@kylinos.cn>
Link: https://lore.kernel.org/r/20261209-kvmarm-resend-v2-20261208-v3-0-ff55f7fc1709@qq.com
Tested-by: Fuad Tabba <fuad.tabba@linux.dev>
Reviewed-by: Fuad Tabba <fuad.tabba@linux.dev>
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

