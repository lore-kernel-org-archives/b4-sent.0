From: Aiden Isik <aidenisik@member.fsf.org>
Subject: [PATCH v4 0/5] arm64: dts: exynos: add initial support for Samsung
 Galaxy Watch FE
Date: Mon, 21 Dec 2026 20:08:54 +0000
Message-Id: <20261221-for-next-lucky7-v4-0-53db140646c2@member.fsf.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFaHKWsC/23NQQ6CMBQE0KuYrq1pPwXElfcwLvj1F6sCpgWiM
 dzdVqMxqctJZt48mCdnybPN4sEcTdbbvgtBLRdMH+uuIW4PITMQUIi1zLnpHe/oNvDLqM/3klO
 OJqtygQckFlZXR8beXuJu/85+xBPpITKxcbR+6N39dTnJ2PvoZaJPkguuwBgELCXWsG2pRXIr4
 82qdw2LFxN8ESlklSIQEK1I16hQaqX/ItkPkokUyQKyliQAStBUVAkyz/MT3B4uGU8BAAA=
X-Change-ID: 20260815-for-next-lucky7-e5bf3950bdbe
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>
Cc: Krzysztof Kozlowski <krzk@kernel.org>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Aiden Isik <aidenisik@member.fsf.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3847;
 i=aidenisik@member.fsf.org; h=from:subject:message-id;
 bh=kAPgP0FYrqcgvsTuTUhvtAlXc+s9IHBREjsmOQ59cGc=;
 b=owEBiQJ2/ZANAwAIAUknAbLEetfrAcsmYgBrKYdXhAQyvTGCjTPYAX9tSEcXktThnbR93HPoy
 99gT5CzXLOJAk8EAAEIADkWIQSDy8UkXGpc3JNbEaVJJwGyxHrX6wUCaymHVxsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwyLDIACgkQSScBssR61+v39xAAoA0suEn7eq80ckeSefNoQbvvfi3rrSN
 HC61PKh+ogt8l2gQZeTBZ8XLKscgDgntMceHj3FDYwRekQXmF5ykdcGZO5823Z7cjmplVLekGme
 8n2n9ESZ31MZcfoV919zbKHzHbSbMOodz7NVFcI5FbzPGkB9dXCmovIW+FRccqx1lvOuhl6d3GI
 oU7+mS9tQyo5cJ42cjoIvodNt/FrQt2y0X8kP3fOzGzQgkHTUOJMkxB6foJATIuD7NBABERbqcN
 jCd2dkm2esagE0+es/vf7xfpfYzcjFYoLzWuuDOZPm8fybK+UbbPlbL9mBafusy5xRew+bXNTPA
 NG3nTV9DSmPxRcHAXquc2KFaMKdjU83LPiPv40QRU7aL9Rwxl83979xukpVeQ2EIx5FFNCw+3NR
 dQqBH96ewCC+p+olOBq405JRNf+4dNGBlDQW5KVV/79asOpK2YQGLgbgtC115/MYOt+J+yXNLz1
 yPZaRpR960fKQHWCYEHqW0C/zzCkSlVn2JjAnM29mg9PcIN8g5IuTBKXbYOKInF2Hk0GZPTh6eb
 i5GnpuIDd2uOAUtBmo6NEMUrcqMuMTM9MCctCkzCUR4G/VAHfO9lHBYkw6r5QKCeb49MqvlFw/o
 QaYcQ68PakDZAsQ0gSAC5kZMOk0lIy32/NKd2ijmNhsYU9J5+0aY=
X-Developer-Key: i=aidenisik@member.fsf.org; a=openpgp;
 fpr=83CBC5245C6A5CDC935B11A5492701B2C47AD7EB
X-Endpoint-Received: by B4 Relay for aidenisik@member.fsf.org/default with auth_id=956
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi there,

This patchset adds initial support for the Exynos5515 SoC, along with
support for the Samsung Galaxy Watch FE (codenamed lucky7), which uses
this SoC.

Support for the following is added:
- Bootloader framebuffer
- Both CPU cores
- Memory
- Generic timer
- CMU_TOP, CMU_FSYS, CMU_PERI clock management units
- ChipID

Currently, these device trees support booting the device to an initramfs.

There are quite a few regions of reserved memory, where usage of them
can crash the system and/or cause unexpected behaviour. Currently, most
of them are named "misc-rmem@addr". They will be given names as their
accompanying device drivers are added and their purpose becomes apparent.
If you would like them named differently, feel free to let me know.

The VGIC maintenance interrupt seems to be unavailable on this SoC.
I cannot find any reference to it, nor usage of it, anywhere.
It *could* very well still exist, but it is a mystery for now (and also
not a *huge* deal on a low-power SoC designed for smartwatches).

I am getting checkpatch warnings on this patchset advising to check
MAINTAINERS as new files were added, but I am ignoring them as the
entirety of arch/arm64/boot/dts/exynos is covered already.

Kind regards,
- Aiden Isik

Signed-off-by: Aiden Isik <aidenisik@member.fsf.org>
---
Changes in v4:
- Correct ordering of Exynos5515 compatibles in samsung-boards.yaml
- Link to v3: https://patch.msgid.link/20261030-for-next-lucky7-v3-0-81e02272ce69@member.fsf.org

Changes in v3:
- Remove watchdog node
- Add required clock properties to sysreg_peri and sysreg_fsys
- Use arm,cortex-a55-pmu compatible instead of arm,armv8-pmuv3 for pmu node
- Fix missing Makefile entry
- Link to v2: https://patch.msgid.link/20261019-for-next-lucky7-v2-0-c4ecab4b1c4c@member.fsf.org

Changes in v2:
- Fix patchset title
- Fix DCO email
- Fix style issues reported by dt-check-style in strict mode
- Added patches which were accidentally dropped in v1
- Fix reserved memory and make all memory accessible in the memory node
- Remove redundant PSCI 1.0 cpu_* function IDs
- Extend GIC registers to correct size
- Correct GIC unit address
- Correct CPU unit address
- Document unavailable VGIC maintenance interrupt
- Remove references to dependencies which have since been merged to this tree
- Link to v1: https://patch.msgid.link/20260817-for-next-lucky7-v1-0-42ffb2b71ba2@member.fsf.org

To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Peter Griffin <peter.griffin@linaro.org>
To: Alim Akhtar <alim.akhtar@samsung.com>
Cc: Krzysztof Kozlowski <krzk@kernel.org>
Cc: devicetree@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-samsung-soc@vger.kernel.org
Cc: linux-kernel@vger.kernel.org

---
Aiden Isik (5):
      dt-bindings: soc: samsung: exynos-sysreg: Add compatibles for Exynos5515
      dt-bindings: soc: samsung: exynos-pmu: Add Exynos5515 compatible
      dt-bindings: arm: samsung: Add lucky7 board binding
      arm64: dts: exynos: Add initial support for Exynos5515 SoC
      arm64: dts: exynos: Add initial support for Samsung Galaxy Watch FE

 .../bindings/arm/samsung/samsung-boards.yaml       |   6 +
 .../bindings/soc/samsung/exynos-pmu.yaml           |   1 +
 .../soc/samsung/samsung,exynos-sysreg.yaml         |   5 +
 arch/arm64/boot/dts/exynos/Makefile                |   1 +
 arch/arm64/boot/dts/exynos/exynos5515-lucky7.dts   | 215 +++++++++++++++++++++
 arch/arm64/boot/dts/exynos/exynos5515.dtsi         | 178 +++++++++++++++++
 6 files changed, 406 insertions(+)
---
base-commit: 993e1bec85faedf90c5d27480793084e54357c09
change-id: 20260815-for-next-lucky7-e5bf3950bdbe

Best regards,
--  
Aiden Isik <aidenisik@member.fsf.org>

