From: Malcolm Macdonald <malcmacd@gmail.com>
Subject: [PATCH 0/2] usb: dwc2: gadget: two fixes for stuck OUT traffic and
 resume
Date: Tue, 08 Dec 2026 08:09:44 +1100
Message-Id: <20261208-dwc2-gadget-fixes-v1-0-1568b806b095@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywqDMBCF4VeRWTsQgwTbVxEXcTJNpwsrGW8gv
 rtRlx+H/+ygnIQV3sUOiRdR+Q8ZVVkAff0QGSVkgzXWVdY0GFayGH2IPOFHNlZ8Ue0bR7UzwUD
 uxsT3kLO2e6xz/2OariM4jhNt03VcdQAAAA==
X-Change-ID: 20261208-dwc2-gadget-fixes-9c4a86c460d0
To: Thinh Nguyen <Thinh.Nguyen@synopsys.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, Marek Szyprowski <m.szyprowski@samsung.com>, 
 Malcolm Macdonald <malcmacd@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796677788; l=2214;
 i=malcmacd@gmail.com; s=b4-relay; h=from:subject:message-id;
 bh=+FobDlbe9hwV8CkqkTEzS449EG9BSNtwm6nknLqb7oo=;
 b=jrPIuLSykCLan0XlzRtWxQUzzU5SYqnYfu0+Ftz+aa4IexN6zTsElfuNQY9GEppIc+6poW3N5
 1LFHHpxGMJoCyqejo8PT7wJZV4JcDmHy5HTmwgf8NyGLzhVLfEgSsbR
X-Developer-Key: i=malcmacd@gmail.com; a=ed25519;
 pk=lNfzs8hyfkJEtisQEVZrLloLvayK2UW73syodewlHPE=
X-Endpoint-Received: by B4 Relay for malcmacd@gmail.com/b4-relay with auth_id=1785
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two dwc2 gadget fixes found while bringing up Linux on an Apple A5
(iPad mini, DWC2 2.72a, out of tree) as a USB gadget, then checked on a
Raspberry Pi Zero 2 W with the Raspberry Pi OS 6.18.60 kernel.

1/2: an OUT endpoint with no request queued takes the host's packet into
the shared RxFIFO, and in DMA mode that stops every OUT endpoint until
the core is reset. One byte written to the host's ttyACM of an ECM+ACM
gadget whose tty is closed is enough (ModemManager's probe does it).
On the Pi (buffer DMA): 7 of 7 stalls without the patch, 0 of 5 with it.

2/2: with power_down NONE and no_clock_gating (s3c6400, rk and
socfpga-agilex params) the core stays in L2 after a bus resume, so the
reply to the host's GET_STATUS fails and the host has to reset the
device. On the Pi with no_clock_gating forced on: 3 of 3 failed resumes
without the patch, 0 of 3 with it.

Both were developed with an AI coding assistant (Anthropic's Claude, run
through Hermes Agent), which traced the bugs, wrote the fixes and
changelogs, and ran the tests; see each changelog.

Not done:
- Runtime tests were on 6.12 (A5) and 6.18.60 (Pi), not on usb-next.
  On usb-next (d6ed2c3c5bb6) it was only compile-tested: x86_64,
  W=1, no new warnings.
- 2/2 is not tested on a board that really has the s3c6400, rk or
  socfpga-agilex params; the Pi only emulates them via no_clock_gating.
- 1/2: the descriptor DMA window described in its changelog (a packet
  back to back with the last request, cores before 2.93a) is not closed
  by this patch and was not tested on the Pi (buffer DMA only).

These are functional bugs that need a USB host connected to the gadget,
not security issues.

---
Malcolm Macdonald (2):
      usb: dwc2: gadget: NAK OUT endpoints that have no request queued
      usb: dwc2: gadget: return to L0 on resume when no low-power state was entered

 drivers/usb/dwc2/core_intr.c | 10 ++++++++++
 drivers/usb/dwc2/gadget.c    | 15 ++++++++++++++-
 2 files changed, 24 insertions(+), 1 deletion(-)
---
base-commit: d6ed2c3c5bb60dc173b2edf38044695b6aefedd2
change-id: 20261208-dwc2-gadget-fixes-9c4a86c460d0

Best regards,
--  
Malcolm Macdonald <malcmacd@gmail.com>

