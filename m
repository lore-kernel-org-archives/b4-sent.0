From: Minhang Zhang <sesame_h@qq.com>
Subject: [PATCH RESEND v2 0/3] KVM: arm64: Fix RAS trapping, DISR state and
 MTE_frac validation
Date: Wed, 09 Dec 2026 09:06:30 +0800
Message-Id: <20261209-kvmarm-resend-v2-20261208-v2-0-d5668bd97691@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJapGGsC/z2MwQrCMBAFf6Xs2YW4WFHP9upBj+Jhk2ztIo2yg
 SCU/rupoMd5w5sJsphKhkMzgUnRrM9UgVYNhIHTXVBjZSBH2zW5HT7KyDaiSZYUsRD+TZB9G31
 03FML9f8y6fX9bV/h3F260xFudfecBb1xCsNS9ptfbBEwzx/YQDORlAAAAA==
X-Change-ID: 20261208-kvmarm-resend-v2-20261208-ce95dbd0af25
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>
Cc: Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, James Morse <james.morse@arm.com>, 
 Ben Horgan <ben.horgan@arm.com>, linux-arm-kernel@lists.infradead.org, 
 kvmarm@lists.linux.dev, Minhang Zhang <zhangminhang@kylinos.cn>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796778398; l=2927;
 i=sesame_h@qq.com; s=20261208-kvmarm-qq; h=from:subject:message-id;
 bh=VmXqA9FlLRsrv6OmqZwuNt0sHUfhtCgIfZcvHkvOjSI=;
 b=MOqvkd82ydCQpn+9yehzkCQdlQW5pC865ssciwfPPBWVMRacBkx3AoUirllC8qxZhs4Rq+e8G
 IPvKlxRWEJBBqHicpeMRUG78v0KWIEt92rpSlvWhCUNP7ojiDdewatg
X-Developer-Key: i=sesame_h@qq.com; a=ed25519;
 pk=3LJtvnpnyAoAfSPUlwnVpl5KvsgRTVX/LO+lD7i9MMU=
X-Endpoint-Received: by B4 Relay for sesame_h@qq.com/20261208-kvmarm-qq with auth_id=1795
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Resending v2 to correct the email threading and submission transport.
The code and commit messages are unchanged from the previous v2.
The cover starts a new thread and each patch replies to this cover.

Previous v2:
https://lore.kernel.org/kvmarm/tencent_1EE9D143682071CF561664BC2FB95E0DFA08@qq.com/

This series fixes RAS trapping, virtual deferred SError state switching,
and MTE_frac validation in arm64 KVM.

Patch 1 traps RAS error record accesses whenever the host's sanitised
ID registers report RAS, even with CONFIG_ARM64_RAS_EXTN disabled. Both
host and protected-mode hyp HCR initialisation are covered.

Patch 2 is a separate fix requested by Fuad Tabba. It saves and restores
VDISR_EL2 based on host RAS support, rather than the configuration-gated
ARM64_HAS_RAS_EXTN capability. With HCR_EL2.AMO set, guest DISR_EL1 uses
VDISR_EL2, so leaving it unswitched can expose syndrome state between
vCPUs scheduled on the same PE, including vCPUs belonging to different VMs.

Patch 3 only applies the MTE_frac compatibility rewrite when KVM's
sanitised MTE field reports MTE2. It retains Fuad's Reviewed-by.

The fixes address separate paths. Patch 3 is independent of the RAS fixes
and can be picked independently. Patch 2 does not depend on a source
change introduced by patch 1.

Changes since v1:
- 1/3: No code or commit-message changes (formerly 1/2).
- 2/3: New separate VDISR_EL2 save/restore fix following Fuad's request.
- 3/3: No code changes; add Fuad's Reviewed-by (formerly 2/2).

v1 cover:
https://lore.kernel.org/kvmarm/tencent_7F4786FE41389F6D2DF278CF72951B9CD209@qq.com/
Fuad's request:
https://lore.kernel.org/kvmarm/CA+EHjTxa8D_iBj1+zPdkUgMioKTdnmoVis8bzrf6_kP=Y+xjiw@mail.gmail.com/

Validation:
Based on Linux v7.4-rc5 (fe6ff8d5d675). The host sys_regs.o and nVHE
aggregate were build-checked with CONFIG_KVM=y and ARM64_RAS_EXTN=y/n
for v1. The new VDISR code was object-build-checked in both VHE and nVHE
with ARM64_RAS_EXTN=y/n; the retained build objects match their logs.
The final three-patch sequence applies to the base and produces the
reviewed source state. No full vmlinux link, KVM runtime testing, or
hardware reproduction of either RAS issue or the MTE issue was performed.

---
Minhang Zhang (3):
      KVM: arm64: Trap RAS error records whenever the host has RAS
      KVM: arm64: Save/Restore guest DISR_EL1 whenever the host has RAS
      KVM: arm64: Only clamp MTE_frac when the VM has MTE

 arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h | 30 +++++++++++++++++++++++++++---
 arch/arm64/kvm/hyp/nvhe/pkvm.c             |  8 +++++---
 arch/arm64/kvm/sys_regs.c                  | 17 +++++++++++++----
 3 files changed, 45 insertions(+), 10 deletions(-)
---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261208-kvmarm-resend-v2-20261208-ce95dbd0af25

Best regards,
-- 
Minhang Zhang <sesame_h@qq.com>

