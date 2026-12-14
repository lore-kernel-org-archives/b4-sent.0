From: Petr Hodina <petr.hodina@protonmail.com>
Subject: [PATCH v2 0/2] dfu: expand env references in dfu_alt_info; export
 kernel_addr_r_size
Date: Tue, 15 Dec 2026 00:31:44 +0100
Message-Id: <20261215-b4-dfu-alt-info-env-expand-v2-0-c3dd6447f5cd@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NSw6DIBQAr2JY9zWI33TVezQuAB/1NRYMILEx3
 r1qL9DlJJOZlQX0hIHdspV5TBTI2R3EJWN6kPaJQP3OTHBR55yXoErozQxyjEDWOECbAJdJ2h7
 aumqkKApdmZbtgcmjoeWMP7ofh1m9UMejeBgDhej857yn/PD+GqUcODSco+JYlarO75N30dm3p
 PGq3Zt127Z9ATaBAMbbAAAA
X-Change-ID: 20261004-b4-dfu-alt-info-env-expand-8657a233c5f8
To: u-boot@lists.u-boot-project.org, Sumit Garg <sumit.garg@kernel.org>, 
 u-boot-qcom@groups.io
Cc: Mattijs Korpershoek <mkorpershoek@kernel.org>, 
 Tom Rini <trini@konsulko.com>, Sean Anderson <sean.anderson@linux.dev>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Antony Kurniawan Soemardi <linux@smankusors.com>, 
 Petr Pavlata <petr@acrux.cz>, David Heidelberg <david@ixit.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>, 
 Lukasz Majewski <lukma@nabladev.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Balaji Selvanathan <balaji.selvanathan@oss.qualcomm.com>, 
 Michael Srba <Michael.Srba@seznam.cz>, Lukasz Majewski <lukma@nabladev.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797291126; l=1864;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=pmYhf8zAg87vlWBJkFKR6xi58JZpGHieqIh2P7pz1Nc=;
 b=L5bWqL9Y1ZvF/nWWDYImfT05aP3JD8yNE2T1b5Zwg0TWmfwOVKOj5xEkcxCSjmaTjPGdm7qiT
 BIC9Y2NhilIAOdaVKxwD0xfM4k8MIQBmcLnQjuCSjiZCKfdPAcs6rgn
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dfu_alt_info is read via env_get() which doesn't expand ${var}
references the way hush does on a command line so a board had to
hardcode the address and size of a buffer it wanted a DFU alt to point at.
This adds the expansion in drivers/dfu/dfu.c and exports kernel_addr_r_size
on Snapdragon next to kernel_addr_r.

The expansion goes into a 1K buffer the size boards already use for
dfu_alt_info and fails with -ENOSPC instead of truncating.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
Changes in v2:
- Use a fixed 1K buffer as the boards do for dfu_alt_info instead of
  guessing the size and check the result of the expansion
- Add KERNEL_ADDR_SIZE for kernel_addr_r_size as for KERNEL_COMP_SIZE
- Link to v1: https://patch.msgid.link/20261004-b4-dfu-alt-info-env-expand-v1-0-700eb0e54b61@protonmail.com

To: u-boot@lists.u-boot-project.org
To: Sumit Garg <sumit.garg@kernel.org>
To: u-boot-qcom@groups.io
Cc: Lukasz Majewski <lukma@nabladev.com>
Cc: Mattijs Korpershoek <mkorpershoek@kernel.org>
Cc: Tom Rini <trini@konsulko.com>
Cc: Petr Hodina <petr.hodina@protonmail.com>
Cc: Ilias Apalodimas <ilias.apalodimas@linaro.org>
Cc: Casey Connolly <casey.connolly@linaro.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>
Cc: Balaji Selvanathan <balaji.selvanathan@oss.qualcomm.com>
Cc: Michael Srba <Michael.Srba@seznam.cz>

---
Petr Hodina (2):
      dfu: expand ${...} env references in dfu_alt_info before parsing
      arm: snapdragon: export kernel_addr_r_size

 arch/arm/mach-snapdragon/board.c |  4 +++-
 drivers/dfu/dfu.c                | 17 ++++++++++++++++-
 2 files changed, 19 insertions(+), 2 deletions(-)
---
base-commit: 673981ba9307e7b48ff1ee7882535c1cc86cf49a
change-id: 20261004-b4-dfu-alt-info-env-expand-8657a233c5f8

Best regards,
--  
Petr Hodina <petr.hodina@protonmail.com>

