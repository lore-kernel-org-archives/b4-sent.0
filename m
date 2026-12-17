From: Andrei Lalaev <andrei.lalaev@anton-paar.com>
Date: Thu, 17 Dec 2026 14:14:45 +0100
Subject: [PATCH] ARM: add Cortex-A76 define
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-cpuinfo-cortex-a76-v1-1-4185b8788c8d@anton-paar.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6DIBBA0auYWXcShgZIepWmC8TBThdgQI2J8
 e5FXb7F/ztULsIVXt0OhVepklMDPToIX59GRhmaQSttSZPDMC2SYsaQy8wbemeRyNin0WZQPkI
 Lp8JRtmv6/tyuS//jMJ8nOI4/k/ZYQXYAAAA=
X-Change-ID: 20261217-cpuinfo-cortex-a76-11563525d0af
To: Sascha Hauer <s.hauer@pengutronix.de>, 
 "open list:BAREBOX" <barebox@lists.infradead.org>
Cc: Andrei Lalaev <andrey.lalaev@gmail.com>, 
 Andrei Lalaev <andrei.lalaev@anton-paar.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797513294; l=1652;
 i=andrei.lalaev@anton-paar.com; s=20250820; h=from:subject:message-id;
 bh=59vkr4MD819a7/IKCSHLiGuoVWWYPB3LgFSo0nUwMbE=;
 b=oSQYClyDSS1Bq2X0+rWumb+05hwmdiEUsAHkHdewbVLoB5k9BWUpOOsLEEGrvAW0EggYc+wq6
 OIh8ZuKCNeAA0FW9z9sUhbESfIu7giVHfcxxmXPERtTfL1s5/XZKiab
X-Developer-Key: i=andrei.lalaev@anton-paar.com; a=ed25519;
 pk=728nZXw7ILalhZmxQ0hPJ77AKRvsdNkq+v6XdryA5fM=
X-Endpoint-Received: by B4 Relay for andrei.lalaev@anton-paar.com/20250820 with auth_id=496
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

There is at least 1 board with A76 in Barebox tree (RPI 5), so add an
appropriate value and update cpuinfo.

Signed-off-by: Andrei Lalaev <andrei.lalaev@anton-paar.com>
---
Tested on RPI5:

  barebox@Raspberry Pi 5 Model B Rev 1.0:/ cpuinfo
  implementer: ARM
  architecture: v8
  core: Cortex-A76 r4p1
  Exception level: 2
  cache: no cache
  Control register: M C P D Z I DT IT U XP TRE AFE

`bfetch` also returns the correct CPU.
---
 arch/arm/cpu/cpuinfo.c         | 3 +++
 arch/arm/include/asm/cputype.h | 1 +
 2 files changed, 4 insertions(+)

diff --git a/arch/arm/cpu/cpuinfo.c b/arch/arm/cpu/cpuinfo.c
index ab760922a5..dd3461897c 100644
--- a/arch/arm/cpu/cpuinfo.c
+++ b/arch/arm/cpu/cpuinfo.c
@@ -239,6 +239,9 @@ static int do_cpuinfo(int argc, char *argv[])
 		case ARM_CPU_PART_CORTEX_A72:
 			part = "Cortex-A72";
 			break;
+		case ARM_CPU_PART_CORTEX_A76:
+			part = "Cortex-A76";
+			break;
 		default:
 			stprintf("core", "unknown (0x%08lx) r%up%u",
 				 mainid, major, minor);
diff --git a/arch/arm/include/asm/cputype.h b/arch/arm/include/asm/cputype.h
index 6fce15c00c..9f633b1e1a 100644
--- a/arch/arm/include/asm/cputype.h
+++ b/arch/arm/include/asm/cputype.h
@@ -126,6 +126,7 @@ static inline int cpu_is_xsc3(void)
 #define ARM_CPU_PART_CORTEX_A55 0xD050
 #define ARM_CPU_PART_CORTEX_A57 0xD070
 #define ARM_CPU_PART_CORTEX_A72 0xD080
+#define ARM_CPU_PART_CORTEX_A76 0xD0B0
 #define ARM_CPU_PART_CORTEX_R5  0xc150
 
 #endif

---
base-commit: 1791be321d4d65779dd392aaf200acaf8ef93fc5
change-id: 20261217-cpuinfo-cortex-a76-11563525d0af

Best regards,
--  
Andrei Lalaev

