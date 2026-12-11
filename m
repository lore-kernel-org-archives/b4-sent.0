From: Minhang Zhang <sesame_h@qq.com>
Subject: [PATCH v4 0/3] KVM: arm64: Require RAS support and fix guest
 RAS/MTE state
Date: Fri, 11 Dec 2026 14:32:26 +0800
Message-Id: <20261211-kvmarm-resend-v2-20261208-v4-0-a0e7d79a6ac0@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPqYG2sC/42OzQ7CIBCEX6XhLIbSQosn38N44GexxJRaMETT9
 N2FJvZovO3szn4zC4oQHER0qhYUILnoJp9Fe6iQHqS/AXYma0QJ5TUlPb6nUYYRB4jgDU4U7xc
 NghlliLSUofz/CGDda2NfrlkrGQGrIL0eCjG1uGyKc3DxOYX3ViLR4v/miR95eSbYMM57ZUTHR
 X2e56OeRlTCUvM3pskYaxmzndV1R8SOWdf1A+fRqMsgAQAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796970749; l=2599;
 i=sesame_h@qq.com; s=20261208-kvmarm-qq; h=from:subject:message-id;
 bh=2YHaT4Mi5YZRW//aDi+/Qy7glJp/o4ZvImCE1gaqZag=;
 b=EzDilHA7vzhnhLGvOxbLUUMWU9qR3BAMVLdeKkBe2QDbgAMT/W9KyDFGnfDTPe+9kBi+zoOwm
 S5HWc8rZc6OANtk8LkU4MANo35gdZjp+ECaZQZwIy0AsYXNnwRGn+I3
X-Developer-Key: i=sesame_h@qq.com; a=ed25519;
 pk=3LJtvnpnyAoAfSPUlwnVpl5KvsgRTVX/LO+lD7i9MMU=
X-Endpoint-Received: by B4 Relay for sesame_h@qq.com/20261208-kvmarm-qq with auth_id=1795
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This revision retains Marc Zyngier's Kconfig replacement for the two
RAS patches from v3, and adds a separate guest-only VDISR_EL2 discard
fix. Marc's authorship and original commit message are preserved in
patch 1.

Patch 2 discards deferred error state when FEAT_RAS is hidden from the
VM: it skips saving VDISR_EL2 on exit and explicitly writes zero on the
next entry. The condition is limited to guest contexts because nVHE
uses the same helpers for the host. The userspace register interface
and vSError injection are unchanged.

Patch 3 is the existing MTE_frac fix, unchanged, with Fuad Tabba's
Reviewed-by retained. The three patches address separate changes.

Changes in v4:
- Drop the v3 RAS trapping and host_has_ras() snapshot implementation.
- Carry Marc's Kconfig fix requiring ARM64_RAS_EXTN for KVM.
- Add a separate guest-only VDISR_EL2 discard fix; retain host handling.
- Keep the MTE_frac fix unchanged, as patch 3.
- v3: https://lore.kernel.org/r/20261209-kvmarm-resend-v2-20261208-v3-0-ff55f7fc1709@qq.com

Validation on Linux 7.4-rc5 (fe6ff8d5d675):
- CONFIG_KVM=y forces CONFIG_ARM64_RAS_EXTN=y; with CONFIG_KVM=n,
  CONFIG_ARM64_RAS_EXTN can remain disabled.
- Built arch/arm64/kvm/ with CONFIG_ARM64_MTE=y and =n, including
  the VHE system-register object and nVHE aggregate.
- Native tests using the source-extracted VDISR functions passed 2048
  configuration combinations and 12288 original/candidate comparisons,
  including a simulated two-VM alternation. This is a fake-register
  branch test, not a real KVM or hardware test.
- No full-kernel link, guest runtime, pKVM runtime, hardware SError,
  ONE_REG ioctl or migration testing was performed.

The VDISR work followed the review request to discard state for
guests that do not expose RAS while preserving host state; its branch
tests used source extraction and simulated register accesses.
AI assistance was used for analysis, implementation.

---
Marc Zyngier (1):
      KVM: arm64: Mandate CONFIG_ARM64_RAS_EXTN for KVM support

Minhang Zhang (2):
      KVM: arm64: Discard guest deferred errors when RAS is hidden
      KVM: arm64: Only clamp MTE_frac when the VM has MTE

 arch/arm64/kvm/Kconfig                     | 1 +
 arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h | 8 +++++++-
 arch/arm64/kvm/sys_regs.c                  | 3 ++-
 3 files changed, 10 insertions(+), 2 deletions(-)
---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261208-kvmarm-resend-v2-20261208-ce95dbd0af25

Best regards,
-- 
Minhang Zhang <sesame_h@qq.com>

