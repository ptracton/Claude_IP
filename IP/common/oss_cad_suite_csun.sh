# oss_cad_suite_csun.sh — OSS CAD Suite on *.csun.edu hosts. Sourced by each IP's setup.sh
# (csun.edu branch, after its PATH update); not meant to be run on its own.
#
# csun.edu has no system-wide OSS CAD Suite; a per-user copy lives in ~/tools/oss-cad-suite
# (override with CLAUDE_OSS_CAD_SUITE). Its bin/ is APPENDED to PATH, so the system tools
# (python3, perl, VCS, Xcelium, SpyGlass, ...) keep precedence; only dot and lsusb overlap.
# The runners read OSS_CAD_SUITE_PATH for their default tool locations.
#
# Verilator 5.043 needs perl-FindBin and libatomic (IT request; installed on dcd159 2026-12-17).
# Each workaround applies only while its package is missing:
#   perl-FindBin  the verilator wrapper does `use FindBin`: a minimal FindBin shim
#                 (verification/tools/csun_perl5/FindBin.pm) goes on PERL5LIB.
#   libatomic     gcc's libatomic.so is a linker script pointing at the missing
#                 /usr/lib64/libatomic.so.1; MAKEFLAGS drops -latomic from Verilator's
#                 thread libraries (CFG_LDLIBS_THREADS, a Verilator make variable only).

# Switch: CLAUDE_OSS_CSUN=1 (default) enables the suite; anything else leaves csun.edu as before
# 2026-12-14 (no Icarus / GHDL / Verilator / Yosys / SBY on PATH, so every runner keeps to the
# Synopsys / Cadence tools; verify_comp-based runners pick tools by PATH). Default 1 since
# 2026-12-17: IT installed perl-FindBin and libatomic (confirmed on dcd159) and the user lifted
# the 2026-12-15 hold on open-source lanes. The two workarounds above stay for hosts still
# missing a package.
_oss_on="${CLAUDE_OSS_CSUN:-1}"
_oss_dir="${CLAUDE_OSS_CAD_SUITE:-${HOME}/tools/oss-cad-suite}"
if [ "${_oss_on}" = "1" ] && [ -d "${_oss_dir}/bin" ]; then
    export OSS_CAD_SUITE_PATH="${_oss_dir}"
    case ":${PATH}:" in
        *":${_oss_dir}/bin:"*) ;;
        *) export PATH="${PATH}:${_oss_dir}/bin" ;;
    esac
    if ! perl -MFindBin -e 1 >/dev/null 2>&1; then
        _shim="${IP_COMMON_PATH}/verification/tools/csun_perl5"
        case ":${PERL5LIB:-}:" in
            *":${_shim}:"*) ;;
            *) export PERL5LIB="${_shim}${PERL5LIB:+:${PERL5LIB}}" ;;
        esac
        unset _shim
    fi
    if [ ! -e /usr/lib64/libatomic.so.1 ]; then
        case " ${MAKEFLAGS:-} " in
            *" CFG_LDLIBS_THREADS="*) ;;
            *) export MAKEFLAGS="${MAKEFLAGS:+${MAKEFLAGS} }CFG_LDLIBS_THREADS=-pthread" ;;
        esac
    fi
else
    unset OSS_CAD_SUITE_PATH
fi
unset _oss_dir _oss_on
