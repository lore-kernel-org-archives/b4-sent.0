From: cross-blip <logoxtaow@proton.me>
Subject: [PATCH RFC 0/4] platform/x86: hp-wmi: OMEN profiles on 8A1A
Date: Sat, 02 Jan 2027 21:10:46 +0300
Message-Id: <20270102-omen-rfc-v1-0-d615a97180f3@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQrCMBAAv1L27EKSggleBR/gtXhItlsbwbRsV
 AqlfzdpjzMMs0JmiZzh0qwg/Is5TqmAPjVAo09PxtgXBqOMVVoZnN6cUAZC11Lwmqx2rYWSz8J
 DXPZVB/fbFR6HzN/wYvrUSc2Cz4xBfKKxqrlf3BmrhG37A8ZQE2uOAAAA
X-Change-ID: 20270102-omen-rfc-83cba1c71837
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798913477; l=5578;
 i=logoxtaow@proton.me; s=omen8a1a; h=from:subject:message-id;
 bh=ycKiIBWkBNm6M9nJgWo6yp1/pFs7EPGlqyyjfN1/X7o=;
 b=6jHrNA4ex362x07/m+UCkQx/xbl4RFsHwz5pYRUlllX0QFioCox9QMwhJRyRDUnI6hTpT3EhM
 Z/xD63wzvZQA+LL1DOTpP1A4k5a2XmLDzOFDjH6gwo+X0Uui2YrPgp5
X-Developer-Key: i=logoxtaow@proton.me; a=ed25519;
 pk=IEZjTGVBJht+d7k1vbwGfrxEhdKeQjr8MPCEZSJtNZw=
X-Endpoint-Received: by B4 Relay for logoxtaow@proton.me/omen8a1a with auth_id=2100
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the HP OMEN 17-ck1xxx tested here, the generic hp-wmi handler
reported performance while the embedded controller (EC) still
reported balanced. In an early test on board 8A1A with BIOS F.23,
selecting the OMEN v1 performance mode changed the EC mode to 0x31
but the GPU limit stayed at 140 W. In a separate test, a GM21 read
after the thermal mode request showed that the GPU power permission
(cTGP) was off. After enabling cTGP with GM22, the reported limit
was 175 W. This series manages both settings through platform_profile.

The first patch adds opt-in checking of fixed-size WMI replies.
The second prepares the OMEN v1 path. The third verifies transitions
and attempts a return to balanced on failure. The fourth enables this
path only for the tested DMI combination and handles AC and resume
events. No new userspace interface, CPU power policy, fan curve or
fixed GPU wattage is introduced.

On battery the hardware runs in balanced mode. The selected profile
remains visible so the driver can restore performance on AC. A new
performance request fails if the adapter cannot be read. If both a
transition and recovery fail, the getter reports an error.

Questions for reviewers
-----------------------

* Is hp-wmi the right place to manage this board's cTGP switch?
* Is the ACPI mains supply name a suitable board property given
  the separate USB supply? Should the BIOS match remain exact
  pending tests on other revisions?
* After a failed repeat request as described below, should the driver
  wait for a power event, resume or explicit write before retrying?

Build and simulated tests
-------------------------

Each patch was built with LLVM W=1 and KCFLAGS=-Werror. A minimal
x86-64 kernel and its modules linked. Additional hp-wmi object builds
covered GCC, i386, x86-64 allmodconfig, built-in hp-wmi, and modular
and disabled AC adapter support.

Tests with simulated WMI, EC and power supplies covered probe, GM28
read errors, a supply with the right name but wrong type, repeated
events, recovery, resume and concurrent removal. In a repeat of an
existing performance request, a failed ADP1 read returned -EIO and
left the simulated hardware balanced. The previous preference stayed
visible. Reads alone did not retry it. A new AC event, a resume or
a successful write reapplied performance. An explicit balanced write
cancelled the preference.

Physical validation of the preceding draft
------------------------------------------

Only C comments and submission text changed after the tests below.

A minimal kernel built from the patched upstream tree booted via UEFI
with Secure Boot enabled. With hp-wmi built in, the provider exposed
balanced and performance. ADP1 was online, the initial profile was
balanced and the kernel taint value was zero. This boot only checked
registration and readback.

The following measurements used a port to 7.4.0-6-cachyos. The
profile functions matched the preceding draft. The surrounding driver
differs in probe ordering and the resume path for other boards.

With performance selected, EC bytes 0x95, 0x62 and 0x63 read
31 06 00 on AC, 30 00 00 on battery and 31 06 00 after reconnect.
All 56 samples with consistent ADP1 readings agreed with the expected
EC state. One more sample spanned the unplug. The requested profile
stayed at performance. There was no independent cTGP readout.

A separate BAT0 check failed on the first of 26 battery samples.
It reported Full. The next sample, 789 ms later, reported Discharging.
Reported capacity later dropped from 100% to 94% between consecutive
samples. The cause remains undetermined.

One AC-powered s2idle cycle completed. The EC read 31 06 00 about
32 ms after the logged suspend exit and again at 2, 6 and 10 seconds.
A subsequent balanced request read 30 00 00. NVIDIA powerd logged
JPAC messages before, during and after the module test.

In a separate AC test, each driver ran three 15-second glmark2
Refract scenes at 2560x1440 off-screen, stock first. Both used the
performance profile, maximum fans and a 60% Intel CPU speed cap.
Over the 10.5 seconds ending 0.5 seconds before each run finished,
NVIDIA reported an enforced limit of 140 W with the stock driver and
175 W with the port. Mean GPU draw was 139.51 W and 166.22 W, and
median frame rates were 3008 and 3025 FPS respectively. These short
runs do not establish sustained power or game performance.

Tool use
--------

I requested Linux platform profile support for my laptop and took
part in physical tests, including AC transitions and checking the
boot result. OpenAI Codex drafted the C changes, commit messages, cover
letter and tests. The investigation included the existing hp-wmi
driver, prior OMEN patches, local ACPI tables, hardware observations
and a study of OMEN Gaming Hub behavior. The goal was to retain the
AC preference on battery and check for regressions on other HP
systems.

---
cross-blip (4):
      platform/x86: hp-wmi: Support fixed-size WMI replies
      platform/x86: hp-wmi: Prepare OMEN v1 profiles for cTGP control
      platform/x86: hp-wmi: Verify OMEN profile and cTGP transitions
      platform/x86: hp-wmi: Enable OMEN profiles on 8A1A with BIOS F.23

 drivers/platform/x86/hp/hp-wmi.c | 440 +++++++++++++++++++++++++++++++++++++--
 1 file changed, 419 insertions(+), 21 deletions(-)
---
base-commit: 47c288728a64eb14e1a8f739bcb6309dcb0173e7
change-id: 20270102-omen-rfc-83cba1c71837

Best regards,
--  
cross-blip <logoxtaow@proton.me>

