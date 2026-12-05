%global debug_package %{nil}

Name:           escape-terminal
Version:        %{?_version}%{!?_version:1.0.0}
Release:        1%{?dist}
Summary:        Terminal escape-room puzzle game written in bash

License:        MIT
URL:            https://github.com/HarshShinde0/escape-terminal
Source0:        %{name}-%{version}.tar.gz

BuildArch:      noarch
Requires:       bash >= 4.0
Requires:       coreutils
Requires:       grep
Requires:       findutils
Requires:       diffutils

%description
Five rooms with five levels each. Every level hides a code inside a
disposable sandbox directory; solve it with real bash commands and
unlock the door. Uses pure bash and adaptive UTF-8 / ANSI terminal
graphics.

%prep
%setup -q

%build
# Pure bash scripts; no compilation needed.

%install
rm -rf %{buildroot}
bash install.sh --prefix /usr --destdir %{buildroot}
rm -rf %{buildroot}%{_datadir}/doc/%{name}

%files
%license LICENSE
%doc README.md
%{_bindir}/escape-terminal
%{_datadir}/escape-terminal
%{_mandir}/man6/escape-terminal.6*
%{_datadir}/bash-completion/completions/escape-terminal

%changelog
* Sat Dec 05 2026 Escape Terminal Maintainers <escape-terminal@covipel.dev> - 1.0.0-1
- Initial 1.0.0 release
