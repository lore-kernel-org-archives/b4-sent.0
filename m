From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 07 Dec 2026 00:34:47 +0800
Subject: [PATCH fixes] riscv: dts: thead: meles: run the eMMC at HS400
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-meles-emmc-fix-v1-1-1d532de0fc82@iscas.ac.cn>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QrCMBAEf6Xccw+SUKz4K6UPMW70xETJqRRK/
 t3Uvu0M7KykKAKlU7dSwVdUnrmB7TsKN5+vYLk0JmfcwTozcsIDykgpcJSF/XG03tgBJkZqp1d
 B0//gRPuad62f8x3hvcWo1h8Bn03YeQAAAA==
X-Change-ID: 20261207-meles-emmc-fix-a871a014e0ff
To: Drew Fustini <fustini@kernel.org>, Guo Ren <guoren@kernel.org>, 
 Fu Wei <wefu@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>, Han Gao <gaohan@iscas.ac.cn>
Cc: Han Gao <rabenda.cn@gmail.com>, linux-riscv@lists.infradead.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796574888; l=1147;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=zHTPVE/DIvSTDUGVjJ+q+oTzgxgJakf2b/t/nS2EuDU=;
 b=BmQspJ3ILzkFOD6IdkFSDrkwVlZ5bqMNam1Kjq1mfQmRk7wjWaivs/Me32E8+WPzEs2nvBh+p
 rss9W9hYqZ4AyxAc3UXlWBxZ4Aor5m1UBTlGSMns7Bs3X7VobA14hLs
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The eMMC node limits the clock to 52 MHz. The module runs HS200 at
49.5 MHz. Reads reach 43.3 MB/s.

Run the module at HS400 with a 198 MHz clock. On a 16 GiB Meles with an
A3A562 module, reads reach 163.7 MB/s. Two 256 MiB reads return the same
data as before.

Fixes: 8360e1bcc246 ("riscv: dts: thead: add Milk-V Meles")
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 arch/riscv/boot/dts/thead/th1520-milkv-meles.dts | 5 ++---
 1 file changed, 2 insertions(+), 3 deletions(-)

diff --git a/arch/riscv/boot/dts/thead/th1520-milkv-meles.dts b/arch/riscv/boot/dts/thead/th1520-milkv-meles.dts
index 1c9de6b37a3e..f23a22c5d08c 100644
--- a/arch/riscv/boot/dts/thead/th1520-milkv-meles.dts
+++ b/arch/riscv/boot/dts/thead/th1520-milkv-meles.dts
@@ -100,9 +100,8 @@ &dpu {
 
 &emmc {
 	bus-width = <8>;
-	max-frequency = <52000000>;
-	cap-mmc-highspeed;
-	mmc-ddr-1_8v;
+	max-frequency = <198000000>;
+	mmc-hs400-1_8v;
 	non-removable;
 	no-sdio;
 	no-sd;

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261207-meles-emmc-fix-a871a014e0ff

Best regards,
--  
Han Gao <gaohan@iscas.ac.cn>

