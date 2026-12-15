package FindBin;
# Minimal FindBin shim (system perl lacks perl-FindBin): $Bin/$Script/$RealBin/$RealScript.
use strict; use warnings; use Cwd qw(abs_path); use File::Basename qw(dirname basename);
use Exporter 'import';
our @EXPORT_OK = qw($Bin $Script $RealBin $RealScript $Dir $RealDir);
our %EXPORT_TAGS = (ALL => \@EXPORT_OK);
our ($Bin, $Script, $RealBin, $RealScript, $Dir, $RealDir);
sub again {
  my $s = $0; $Script = basename($s); $Bin = abs_path(dirname($s)) // dirname($s);
  my $r = abs_path($s) // $s; $RealScript = basename($r); $RealBin = dirname($r);
  ($Dir, $RealDir) = ($Bin, $RealBin);
}
again(); 1;
