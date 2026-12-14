From: Minhang Zhang <sesame_h@qq.com>
Subject: [PATCH v5 0/3] KVM: arm64: Require RAS support and fix guest
 RAS/MTE state
Date: Mon, 14 Dec 2026 17:22:35 +0800
Message-Id: <20261214-kvmarm-resend-v2-20261208-v5-0-1c651d25174b@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFy1H2sC/43OQQ7CIBAF0KsY1mIACxRX3sO4oDBYYtoqGKJpe
 nehiY1uGnd8GN6fEUUIHiI6bEYUIPnohz4Hvt0g0+r+AtjbnBEjTFBGanxNnQ4dDhChtzgxvLw
 YUNw2lmjHOMr/bwGcf8726ZxzoyPgJujetEVMHJebMtn6+BjCa14isTL/6VMrfflMsOVC1I1VU
 ih6vN93ZuhQKUv7v5l9Zpzj3ElnqCTqh6m+GErXmCozmoC0UmmhDVmYaZre5pPqQGcBAAA=
X-Change-ID: 20261208-kvmarm-resend-v2-20261208-ce95dbd0af25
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797240159; l=2133;
 i=sesame_h@qq.com; s=20261208-kvmarm-qq; h=from:subject:message-id;
 bh=W123xVHuxngvkUszRWkFULosIq/qFXaVwucMSV5/71M=;
 b=ac0XQYcO0G8OPnLo8vbcrxSCIZfhsGz9Q/hBb5ZPcgpHVbSlRfD3PQFwafFaPdA2xNIK764AF
 n0ShiF52IqeCXOUr77VxYorqQFkTmqjcEzNK5zBPLUfTIksKbtuzWUC
X-Developer-Key: i=sesame_h@qq.com; a=ed25519;
 pk=3LJtvnpnyAoAfSPUlwnVpl5KvsgRTVX/LO+lD7i9MMU=
X-Endpoint-Received: by B4 Relay for sesame_h@qq.com/20261208-kvmarm-qq with auth_id=1795
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series makes KVM select ARM64_RAS_EXTN, clears the guest's view
of DISR_EL1 when RAS is hidden, and fixes ID_AA64PFR1_EL1 restore for
VMs without MTE on hosts that lack asynchronous tag check faults.

Changes since v4
- Patch 1 adds a Fixes tag for the commit that gated the TEA and TERR
  traps on ARM64_HAS_RAS_EXTN and links to the original report. Marc's
  code and description are unchanged.
- Patch 2 follows Marc's suggestion to skip VDISR_EL2 accesses for the
  nVHE host and simplify the nested vSError checks. The Fixes tag now
  points to 18fbc24707db, which introduced the state selection logic.
- Patch 3 is unchanged apart from the Tested-by tag.
- v4: https://lore.kernel.org/r/20261211-kvmarm-resend-v2-20261208-v4-0-a0e7d79a6ac0@qq.com

Thanks to Fuad for testing and reviewing v4. His tags are retained on
patches 1 and 3. They are not carried over to patch 2 because its host
path has changed. Guest runtime testing of the revised patch remains
pending.

The series was built for arch/arm64/kvm/ with ARM64_MTE enabled and
disabled. Configuration checks confirmed that ARM64_RAS_EXTN is forced
on when KVM is enabled and can remain disabled when KVM is disabled.
Local tests using the extracted save and restore helpers with mock
registers covered 2048 combinations, including host and guest contexts.
v5 has not yet been run in a guest, and migration has not been tested.
AI assistance was used for analysis and implementation.

---
Marc Zyngier (1):
      KVM: arm64: Mandate CONFIG_ARM64_RAS_EXTN for KVM support

Minhang Zhang (2):
      KVM: arm64: Clear the guest's view of DISR_EL1 when RAS is hidden
      KVM: arm64: Only clamp MTE_frac when the VM has MTE

 arch/arm64/kvm/Kconfig                     |  1 +
 arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h | 15 ++++++++-------
 arch/arm64/kvm/sys_regs.c                  |  3 ++-
 3 files changed, 11 insertions(+), 8 deletions(-)
---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261208-kvmarm-resend-v2-20261208-ce95dbd0af25

Best regards,
-- 
Minhang Zhang <zhangminhang@kylinos.cn>

