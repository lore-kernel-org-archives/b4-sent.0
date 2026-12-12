From: Joe <joe@sudmix.de>
Subject: [PATCH 0/3] Ask again for a changed WPA3 password
Date: Sat, 12 Dec 2026 14:08:16 +0100
Message-Id: <20261212-sae-ask-again-v2-v1-0-01ca4caf2610@sudmix.de>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MMQqAMAxA0atIZgNtsA5eRRxCjRqEKg0UoXh3i
 +Mb/q9gklUMpq5ClqKmV2rwfQfx4LQL6toM5Gj05AmNBdlO5J01YSGMMvIaogthYGjZnWXT51/
 Oy/t+S2teL2IAAAA=
X-Change-ID: 20261212-sae-ask-again-v2-ce6ad5c0554a
To: iwd@lists.linux.dev
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797080913; l=1520;
 i=joe@sudmix.de; s=default; h=from:subject:message-id;
 bh=6kePcDvqtBTcdTHk0k3U3eQnL11KHAg/whZgBmBxnMQ=;
 b=4xyeXttpSUY5x6MWeXwtz9fe93ZEwj0otQfLiug/67tRzAGaCaFxQwRLBqq4udlSH2Qd3pQhj
 9JBWgIPIVtkDZRJNJRB4rFRuW8w9M63OdatoiElY303Mq7Cy8vI9DXR
X-Developer-Key: i=joe@sudmix.de; a=ed25519;
 pk=vaX11uVm57me/1N8otNmzMMnsE+f0U3/Hi9TCPbnvZM=
X-Endpoint-Received: by B4 Relay for joe@sudmix.de/default with auth_id=1151
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the password of a known WPA3 network is changed on the AP, iwd
keeps connecting with the saved passphrase and never asks the agent
for the new one, unlike for WPA2-PSK. The only way to enter the new
password is to forget the network first.

Patch 1 treats the Challenge Failure that hostapd sends for a Confirm
that does not verify as a wrong password, as Unspecified Failure
already is. Patch 2 reports that as a handshake failure, so that
station asks for the passphrase on the next Connect(). Patch 3 adds an
autotest.

All testSAE autotests pass with the series; the new test fails without
patches 1 and 2. Run on its own, timeout_test.py
test_sta_confirm_not_acked fails here with and without the series
(UML, Linux 7.3-rc6). To run on this kernel, tools/hwsim needed a local
change, as it refuses radios with more than two addresses in sysfs.

---
Joe (3):
      sae: treat Challenge Failure on Confirm as -ENOKEY
      netdev: handle SAE -ENOKEY as a handshake failure
      autotests: add SAE test for a changed password

 autotests/testSAE/password_changed_test.py     | 70 ++++++++++++++++++++++++++
 autotests/testSAE/profiles/ssidSAE.psk.changed |  2 +
 src/netdev.c                                   | 13 +++++
 src/sae.c                                      |  9 +++-
 4 files changed, 92 insertions(+), 2 deletions(-)
---
base-commit: d003d0e593323b3de427f01284ede81ba61e9dcc
change-id: 20261212-sae-ask-again-v2-ce6ad5c0554a

Best regards,
-- 
Joe <joe@sudmix.de>

