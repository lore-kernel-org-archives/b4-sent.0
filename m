From: Zaid Al Shareef <zillowez@proton.me>
Subject: [PATCH 0/2] x86/efi: Fix mixed mode boot with RAM above 4 GiB
Date: Tue, 22 Dec 2026 17:43:14 +0300
Message-Id: <20261222-x86-efi-mixed-fixes-v1-0-80ec5efaa978@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3JSwqAMAwFwKuEtzZQA1bpVcSF2qhZ+KEFKYh3F
 5ztPMiaTDMCPUh6W7bzQKC6IszbeKzKFhEI4sTXIsKl86yL8W5FIy9WNHMrjffTHJ1rHCrClfQ
 PBOqH9/0ABTSkg2UAAAA=
X-Change-ID: 20261222-x86-efi-mixed-fixes-72566bcd0050
To: Ard Biesheuvel <ardb@kernel.org>, x86@kernel.org
Cc: Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Thomas Gleixner <tglx@kernel.org>, Ingo Molnar <mingo@redhat.com>, 
 Borislav Petkov <bp@alien8.de>, Dave Hansen <dave.hansen@linux.intel.com>, 
 "H. Peter Anvin" <hpa@zytor.com>, linux-efi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zaid Al Shareef <zillowez@proton.me>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1591; i=zillowez@proton.me;
 h=from:subject:message-id; bh=587DPEUc+ecyTsHolT/8Xr3JhjV7mygTJd/XSKGYyoE=;
 b=owGbwMvMwCW2Q1y7tq7yKhvjabUkhmytnn5HwRMyjCY8bVIurNUTxb1WSVxbzVjyyf7Z1C0cm
 2ZPsm/sKGVhEONikBVTZJG/utz9VqB0oG5ZvxbMHFYmkCEMXJwCMBGrJwz/08ysehaH3lsZn2LE
 63rrFf+eUIZuGc79cxyXydY9dDN8xcjwj9t3Gqfg/eub4vd2zKt7YD7vsOXXHTvXyUaqLS9eG3G
 cGQA=
X-Developer-Key: i=zillowez@proton.me; a=openpgp;
 fpr=1FD5A747DA511B512D768F2AB8172B7D7E79D506
X-Endpoint-Received: by B4 Relay for zillowez@proton.me/default with auth_id=1965
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A 64-bit kernel booted by 32-bit EFI firmware (mixed mode) can hang or
crash early, with a black screen, when the machine has RAM above 4 GiB.
There are two independent causes, both of them a physical address that
the 32-bit firmware only gets the low half of:

 - the memory map passed to SetVirtualAddressMap() can be allocated above
   4 GiB (patch 1);
 - KASLR in the decompressor can place the kernel, and with it the
   trampoline the firmware returns to, above 4 GiB when the boot loader
   does not go through the EFI stub (patch 2).

Both were found while debugging why a distribution's ISO did not boot in
QEMU with IA32 OVMF. I have not reproduced either on real hardware.

Testing: with both patches on 7.3.9, the ISO booted 4 out of 4 times in
that test. The patches apply unchanged to v7.4, on which this series is
based, but I have not booted v7.4 with them.

An AI coding assistant (Claude Opus 5.5 in Claude Code) helped to find the
causes and to write the patches, as each changelog says.

Signed-off-by: Zaid Al Shareef <zillowez@proton.me>
---
Zaid Al Shareef (2):
      x86/efi: Allocate the runtime memory map below 4 GiB in mixed mode
      x86/boot/KASLR: Keep the kernel below 4 GiB on 32-bit EFI firmware

 arch/x86/boot/compressed/kaslr.c | 15 +++++++++++++++
 arch/x86/platform/efi/efi.c      | 10 +++++++++-
 2 files changed, 24 insertions(+), 1 deletion(-)
---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261222-x86-efi-mixed-fixes-72566bcd0050

Best regards,
-- 
Zaid Al Shareef <zillowez@proton.me>

