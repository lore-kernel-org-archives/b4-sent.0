From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH 0/2] i3c: mipi-i3c-hci: check the response data length in
 PIO mode
Date: Thu, 10 Dec 2026 19:52:05 +0800
Message-Id: <20261210-mipi-i3c-hci-pio-resp-v1-0-cd7b8e818b04@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGWSGmsC/22MQQrCMBBFr1Jm7UAnxVK9irhI4mhGMA0zKkLp3
 Zvo1uX7vP8WMFZhg2O3gPJbTOZcgXYdxOTzjVEulcH1biRHPT6kCMoQMUXBIjMqW8G9Z+emcBh
 pIqjfonyVz7d7Ov/YXuHO8dlizQjeGIP6HFOb/mebBOu6AT+exwSmAAAA
X-Change-ID: 20261210-mipi-i3c-hci-pio-resp-5ae228b96181
To: Alexandre Belloni <alexandre.belloni@bootlin.com>
Cc: Frank Li <Frank.Li@nxp.com>, Adrian Hunter <adrian.hunter@intel.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, linux-i3c@lists.infradead.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796903525; l=688;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=tXZcWcx4d06pPBQyWjmUscAKFBS5/kOueiCo5oh4gzw=;
 b=ftwgNaV6D7oJTnaA3rMvvC7VM1ZxMM73sem+BI8R9K+9YSRhQyfzwV2qem76e62A+MuNV88sg
 R04vi8aUBPdDL+aWHgEz2ELsZeO2TfUx1OJg+2/9jcd8UihSLYNrfrO
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patch 2 rejects a PIO read response that is longer than the read buffer,
as for a bad TID. Patch 1 first fixes that error path, where
hci_pio_process_cmd() can pass NULL to hci_pio_write_cmd().

I used an LLM to help write the harness and these patches.

---
Maoyi Xie (2):
      i3c: mipi-i3c-hci: stop the PIO command loop after an error
      i3c: mipi-i3c-hci: check the response data length in PIO mode

 drivers/i3c/master/mipi-i3c-hci/pio.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)
---
base-commit: 7e0cef0dcbe0c561f09e8bbb950617ac36fb7dcb
change-id: 20261210-mipi-i3c-hci-pio-resp-5ae228b96181

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

