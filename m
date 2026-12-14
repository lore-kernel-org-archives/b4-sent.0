From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 14 Dec 2026 19:43:10 +0800
Subject: [PATCH v5 02/12] mailbox: th1520: allow building on Zhihe A210
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-a210-scmi-v5-2-11697f355c38@iscas.ac.cn>
References: <20261214-a210-scmi-v5-0-11697f355c38@iscas.ac.cn>
In-Reply-To: <20261214-a210-scmi-v5-0-11697f355c38@iscas.ac.cn>
To: Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 Zhiguo Zhu <zhiguo.zhu@linux.alibaba.com>, 
 Jassi Brar <jassisinghbrar@gmail.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Thomas Gleixner <tglx@kernel.org>, 
 Radu Rendec <radu@rendec.net>, Samuel Holland <samuel.holland@sifive.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Anup Patel <anup@brainfault.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, Michal Simek <michal.simek@amd.com>, 
 Drew Fustini <fustini@kernel.org>, Guo Ren <guoren@kernel.org>, 
 Fu Wei <wefu@redhat.com>, Michal Wilczynski <m.wilczynski@samsung.com>, 
 Icenowy Zheng <uwu@icenowy.me>, Inochi Amaoto <inochiama@gmail.com>, 
 Yao Zi <me@ziyao.cc>, Jiaxun Yang <jiaxun.yang@flygoat.com>, 
 Vivian Wang <dram+linux@dram.page>
Cc: linux-riscv@lists.infradead.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, Paul Walmsley <paul.walmsley@sifive.com>, 
 linux-serial@vger.kernel.org, Han Gao <rabenda.cn@gmail.com>, 
 Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797248597; l=1421;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=qfk8MQIbYYV9qHyr3Rxc9ys1kSjkSMmsHPCP0NdJr8k=;
 b=hnTi7bBDFpEbas0jhOpKR7gPiZIPCw4+H1NXdqoUmjcOCLm6LNSVG05jANVuC1WeiwGHztZQn
 m6WRGZeM5kXChtU0SXalIkmtYRJLhz1RX+YgcZ4ceWKFiW5xE5ysUPW
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Zhihe A210 application processors use the TH1520 mailbox driver.
The driver depends on ARCH_THEAD, which A210 kernels do not need.

Allow the driver on ARCH_ZHIHE.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/mailbox/Kconfig | 12 ++++++------
 1 file changed, 6 insertions(+), 6 deletions(-)

diff --git a/drivers/mailbox/Kconfig b/drivers/mailbox/Kconfig
index ab869769e278..68d93ae26d4a 100644
--- a/drivers/mailbox/Kconfig
+++ b/drivers/mailbox/Kconfig
@@ -360,13 +360,13 @@ config QCOM_IPCC
 
 config THEAD_TH1520_MBOX
 	tristate "T-head TH1520 Mailbox"
-	depends on ARCH_THEAD || COMPILE_TEST
+	depends on ARCH_THEAD || ARCH_ZHIHE || COMPILE_TEST
 	help
-	  Mailbox driver implementation for the Thead TH-1520 platform. Enables
-	  two cores within the SoC to communicate and coordinate by passing
-	  messages. Could be used to communicate between E910 core, on which the
-	  kernel is running, and E902 core used for power management among other
-	  things.
+	  Mailbox driver implementation for the Thead TH-1520 and Zhihe A210
+	  platforms. Enables two cores within the SoC to communicate and
+	  coordinate by passing messages. Could be used to communicate between
+	  the application processors, on which the kernel is running, and E902
+	  core used for power management among other things.
 
 config CIX_MBOX
         tristate "CIX Mailbox"

-- 
2.55.0

