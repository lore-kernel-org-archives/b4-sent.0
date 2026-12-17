From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Subject: [PATCH 0/2] arm64: dts: qcom: sm8550: fix the L2 cache topology
 and add cache sizes
Date: Thu, 17 Dec 2026 23:13:55 +0700
Message-Id: <20261217-sm8550-cache-v1-0-b658b4ce0dfa@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrBtwIrHVqxQXZhzrFNSSUREkd
 zfW5Vv8f4ByEFaoswMCb6IyTwn4yICGdvqwkS4ZbG5LtPg0Or6cyw21NLCpHHLhKyLrEFLyC9z
 L/t+9m9u6+i/Tcj0gxhMAGkNIcAAAAA==
X-Change-ID: 20261217-sm8550-cache-951e3b9cc251
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>, 
 map220v <map220v300@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797524037; l=689;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=P6BRbhfrDsDzg9r4VpKKbCSnOsphH/hIN5KV1ljcj6s=;
 b=itsKZOlOG5qBYMrHEhlySR+kik4+c9qzbfQIuSWCJwseerY1cuOENwKzAF7MIqt2hoo640rMc
 D84SFj1mIuICk99/CLMQIVTabhsY1Mvrn8IDwkZtMvJxSmDgnw1WLPr
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CPU2 is described with its own L2 cache while it shares the one of
CPU1. Fix that, then add the cache sizes, read from CCSIDR_EL1 on an
Ayaneo Pocket DS (QCS8550).

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Alexandre Hamamdjian (2):
      arm64: dts: qcom: sm8550: fix the L2 cache of CPU2
      arm64: dts: qcom: sm8550: add CPU cache sizes

 arch/arm64/boot/dts/qcom/sm8550.dtsi | 80 ++++++++++++++++++++++++++++++++----
 1 file changed, 73 insertions(+), 7 deletions(-)
---
base-commit: 7689e5ba871e9f586cf016f475187f3a31f645bd
change-id: 20261217-sm8550-cache-951e3b9cc251

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

