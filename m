From: Shashwath <shashwath.manjunath@gmail.com>
Subject: [PATCH 0/2] EDITME: cover title for b4/n94ap-dts
Date: Fri, 11 Dec 2026 22:41:25 -0800
Message-Id: <20261211-b4-n94ap-dts-v1-0-cba70d523765@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQqDMBBA0avIrB1wQgi0VykuYjJpp4tUMipC8
 O5Gu3yL/ysoF2GFZ1eh8CYqv9xAfQfh4/ObUWIzmME4MkQ4WcwP62eMi6JNQ3DkYrLGQ0vmwkn
 2e/ca/9Z1+nJYrgccxwmHIXYbcAAAAA==
X-Change-ID: 20261211-b4-n94ap-dts-4f0c616df42a
To: conor+dt@kernel.org, robh@kernel.org, krzk+dt@kernel.org
Cc: Shashwath <shashwath.manjunath@gmail.com>, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797057690; l=648;
 i=shashwath.manjunath@gmail.com; s=20261212; h=from:subject:message-id;
 bh=hC84mPT6A7pJGl5INR3/8aeVW4GUAnH7/gbDfBp2Ryw=;
 b=eTMgbOdKZUCj3R2bA0XdBa7A/Wvc6AZZKklFCOIV+s4Nt9KcbKjT71qyjHXTv7up84xjDQvKz
 BgmXrcDd7d4A330NsoZaWXl0QaZ9/DSZFgWvACZW6tqKE8GrVBFbOFx
X-Developer-Key: i=shashwath.manjunath@gmail.com; a=ed25519;
 pk=OqQm/YEIYLuONoRtwHHf3VSE6Jg4wn21ww0OWzg6Wgg=
X-Endpoint-Received: by B4 Relay for shashwath.manjunath@gmail.com/20261212 with auth_id=1852
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Signed-off-by: Shashwath <shashwath.manjunath@gmail.com>
---
Shashwath (2):
      ARM: dts: apple: Add Apple iPhone 4S (N94AP / S5L8940X) device tree
      dt-bindings: interrupt-controller: Add Apple AIC1 binding and Makefile

 .../bindings/interrupt-controller/apple,aic1.yaml  |  67 ++
 arch/arm/boot/dts/apple/Makefile                   |   1 +
 arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts      | 801 +++++++++++++++++++++
 3 files changed, 869 insertions(+)
---
base-commit: adc218676eef25575469234709c2d87185ca223a
change-id: 20261211-b4-n94ap-dts-4f0c616df42a

Best regards,
--  
Shashwath <shashwath.manjunath@gmail.com>

