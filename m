From: Lawrence Lin <deduce@gmail.com>
Subject: [PATCH RFC 0/2] ftrace: Drop weak function entries of modules at
 build time
Date: Sat, 12 Dec 2026 22:35:43 -0600
Message-Id: <20261212-ftrace-mod-weak-buildtime-v1-0-65531f7459df@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywrCMBQFf6XctReaUCq6FfwAt+IijxO9ah8ka
 RVK/92oyxmYWSghChLtq4UiZkky9AXUpiJ3M/0VLL4w6Vq3SivNIUfjwN3g+QXzYDvJ02fpwFv
 rQ1sbONXsqPRjRJD3732m0/FAl79Mk73D5e+V1vUD3CUU54IAAAA=
X-Change-ID: 20261212-ftrace-mod-weak-buildtime-7bdf60aec149
To: Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Petr Pavlu <petr.pavlu@suse.com>, Nathan Chancellor <nathan@kernel.org>, 
 Nicolas Schier <nsc@kernel.org>
Cc: Luis Chamberlain <mcgrof@kernel.org>, 
 Daniel Gomez <da.gomez@kernel.org>, Sami Tolvanen <samitolvanen@google.com>, 
 Aaron Tomlin <atomlin@atomlin.com>, Stanislaw Gruszka <stf_xl@wp.pl>, 
 David Laight <david.laight.linux@gmail.com>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Yaxiong Tian <tianyaxiong@kylinos.cn>, Tiezhu Yang <yangtiezhu@loongson.cn>, 
 Mitch Hen Chez <mitch9654@gmail.com>, linux-modules@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 linux-kbuild@vger.kernel.org, Lawrence Lin <deduce@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797136551; l=4002;
 i=deduce@gmail.com; s=default; h=from:subject:message-id;
 bh=kmw1hP6+lrqjmLp16Zd56pjrO0A5m92pRctXImuoh1k=;
 b=95sD/8SfO5Y5QVtIz/dxvtvJRIminXsWJO/96o/UlKfLoBSYYpQI9Tak09lxTpQRejbATcrQN
 H8A9JSBhP2jBMH6vkcrtWCo6i0ZD9petppOnmyyxLzRjvdM6X05mAAA
X-Developer-Key: i=deduce@gmail.com; a=ed25519;
 pk=Ws6hmG/zoco3lMoykbeaYjo9S7a6sDddQY8EALjp9cM=
X-Endpoint-Received: by B4 Relay for deduce@gmail.com/default with auth_id=1106
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This is the build-time prototype from the discussion of v3 of "ftrace:
Drop weak function locations of modules when loading them" [1], which
Steve asked to see [2]. It is not meant for merging as it is.

Patch 1 adds a host tool that is run on each module after it is linked.
It drops the __mcount_loc entries that are in no function symbol, which
are those of weak functions that were overridden inside the module, as
commit ef378c3b8233 ("scripts/sorttable: Zero out weak functions in
mcount_loc table") does for vmlinux. Patch 2 then skips the check in
ftrace_module_enable() that exists to find them.

Measured on x86_64, on top of ftrace/for-next at 976c208caaf2, in a
virtme-ng guest on a Ryzen 7 8745HS, one .config for all kernels, median
of 10 loads.

Time in ftrace_module_enable():

            for-next    patch 1     patch 1+2
  amdgpu    11.07 ms    10.73 ms    0.06 ms
  xfs        4.58 ms     4.52 ms    0.02 ms
  i915       3.82 ms     3.69 ms    0.02 ms
  kvm        1.44 ms     1.44 ms    0.01 ms

Time in ftrace_module_init() and ftrace_module_enable() together:

  amdgpu    16.93 ms    16.44 ms    5.78 ms

Time for insmod to return:

  amdgpu    150.4 ms    148.9 ms    137.4 ms

Of the 49899 __mcount_loc entries in the 52 modules of that build, 18 are
dropped, all in kvm.ko. available_filter_functions has 88628 lines with
for-next and 88610 with either patch applied: the 18
__ftrace_invalid_address___ lines of kvm are gone and the other lines are
the same. A module built with M= that has an overridden weak function
loses its one such line too. The ftrace selftests give the same result
for every test with for-next and with both patches (89 pass, 8
unresolved, 82 unsupported in this config, none fail).

What is not solved:

- Patch 2 breaks modules whose local symbols were removed, as with
  INSTALL_MOD_STRIP=--strip-unneeded. kvm.ko stripped that way has no
  symbol for 629 of its functions. for-next and patch 1 disable those
  records. With patch 2 they are no longer disabled, and reading
  available_filter_functions hits the WARN_ON_ONCE() in t_show(). The
  build step cannot help here, as the symbols are removed after it. If
  ftrace_module_enable() has to keep a check for records without a
  symbol, it is back to what it costs in for-next, and patch 1 only
  removes the placeholder lines.

- As in vmlinux, the call to __fentry__ in a dropped weak function is
  no longer turned into a nop, as there is no record for it. Nothing can
  reach that code [3].

- x86_64 only. The tool reads ELF64 files of the byte order of the host
  with RELA relocations, and does not handle entries that are in front
  of the function, as on arm64 and riscv. Petr suggested to do this in
  scripts/sorttable.c, next to the code for vmlinux [4]; this is a
  separate tool only because that was the quickest way to try it.

- Not tested: the livepatch selftests, other architectures, clang.

The patches were written with an AI assistant.

[1] https://lore.kernel.org/all/20261206-ftrace-mod-bsearch-v3-0-2c94043621d6@gmail.com/
[2] https://lore.kernel.org/all/20261212210601.6f28eb62@robin/
[3] https://lore.kernel.org/all/20261211213410.3283730-1-deduce@gmail.com/
[4] https://lore.kernel.org/all/48dcc9e2-74a7-46a8-8701-6233d251c0ea@suse.com/

---
Lawrence Lin (2):
      ftrace: Drop weak function entries of modules at build time
      ftrace: Skip the weak function check when enabling a module

 kernel/trace/Kconfig      |   9 +++
 kernel/trace/ftrace.c     |   6 +-
 scripts/.gitignore        |   1 +
 scripts/Makefile          |   1 +
 scripts/Makefile.modfinal |   7 +-
 scripts/mod-weak-mcount.c | 196 ++++++++++++++++++++++++++++++++++++++++++++++
 6 files changed, 217 insertions(+), 3 deletions(-)
---
base-commit: 976c208caaf22187bb19c0efbccc73da86961584
change-id: 20261212-ftrace-mod-weak-buildtime-7bdf60aec149

Best regards,
--  
Lawrence Lin <deduce@gmail.com>

