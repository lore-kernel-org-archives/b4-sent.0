From: Long Zhao <longzhao@ambarella.com>
Subject: [PATCH v2 0/2] serial: add Ambarella CV75 8250_dw quirks
Date: Tue, 01 Dec 2026 12:54:07 +0800
Message-Id: <20261201-cv75-uart-v2-0-12a661f9555e@ambarella.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAO9SDmsC/02NQQ6CMBAAv0L2bE1bEKgn/2E4LHWRGqCmhUZD+
 ncpxsTjJJOZFTw5Qx7O2QqOgvHGThvIQwa6x+lOzNw2BsllKTivmA7ViS3oZlYUWHKp2lLnAjb
 /6agzr711bb7sl/ZBek6BZPTGz9a991kQyft11V83CMZZXmuuauoQlbrg2KKjYcCjtiM0McYPY
 87enLgAAAA=
X-Change-ID: 20261007-cv75-uart-44a6029b6c31
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, linux-serial@vger.kernel.org
Cc: Long Zhao <zl020895@163.com>, linux-kernel@vger.kernel.org, 
 Long Zhao <longzhao@ambarella.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org, 
 Andy Shevchenko <andriy.shevchenko@linux.intel.com>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796100855; l=1249;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=I3rhEncyXhVRKiw0xXJyNDYH/6cqzUiTQLOf8wOL7NU=;
 b=yhHXxJENvkOPg0Ll+A38U2j6WmaceGJXrSsemWbWjSS9rSP5oGjv7IQwQ3UyxhHYIbhfjqqcy
 Aztvs3cW5w6BVKai+x9I9rsVOzdQGMToI5S/jnPgubq5kkmcGCue217
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Split from the combined CV75 bring-up series. The 8250_dw driver does
not depend on ARCH_AMBARELLA.

The Ambarella vendor prefix is already in linux-next. The CV75 DT is
also upstream and uses ambarella,cv75-uart; this series documents that
compatible and adds the matching 8250_dw quirks so dtbs_check stays
clean.

Link: https://patch.msgid.link/20261009-cv75-uart-v1-0-38c098efaa99@ambarella.com

Changes in v2:
- Resend after the ambarella vendor prefix landed in linux-next. No
  code change. (Rob)

To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>
To: Jiri Slaby <jirislaby@kernel.org>
To: linux-serial@vger.kernel.org
Cc: Long Zhao <zl020895@163.com>
Cc: linux-kernel@vger.kernel.org

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
Long Zhao (2):
      dt-bindings: serial: snps-dw-apb-uart: add ambarella,cv75-uart
      serial: 8250_dw: add Ambarella CV75 quirks

 .../bindings/serial/snps-dw-apb-uart.yaml          |  1 +
 drivers/tty/serial/8250/8250_dw.c                  | 32 ++++++++++++++++++++++
 2 files changed, 33 insertions(+)
---
base-commit: 34cf6dafc47441dfb6b356a095b89c3585a93714
change-id: 20261007-cv75-uart-44a6029b6c31

Best regards,
--  
Long Zhao <longzhao@ambarella.com>

