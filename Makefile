# Render every diagram in diagrams/ with a selectable theme from themes/.
#
#   make                      render with the default theme
#   make THEME=modern-dark    choose a theme
#   make THEME=modern-dark FORMAT=png
#   make all-themes           render with every theme
#   make PLANTUML="java -jar /path/to/plantuml.jar"
#   make GOOGLE_FONTS=no      SVGs without the Google Fonts import
#   make install-fonts        install the fonts for you, so browsers show SVGs right

THEME    ?= modern
FORMAT   ?= svg
PLANTUML ?= plantuml

# SVGs name their font but do not embed it. With GOOGLE_FONTS=yes, each SVG
# imports the theme's font from Google Fonts, for readers who lack it.
GOOGLE_FONTS ?= yes

FONTS := $(wildcard fonts/*.otf fonts/*.ttf)

empty :=
space := $(empty) $(empty)

# Java options, added to any already set in the environment:
# - headless: PlantUML never opens a window or a Dock icon;
# - fontpath: Java also loads the fonts in fonts/, so they need no installing.
#   Quoted so Java accepts a project path that contains spaces.
# Inner makes, such as the ones all-themes runs, inherit the result and would add
# the options again. So the first run of this Makefile saves the options it found,
# and every run starts from that copy. This works however deep this Makefile
# runs, including from another Makefile.
ifeq ($(origin ORIG_JAVA_TOOL_OPTIONS),undefined)
export ORIG_JAVA_TOOL_OPTIONS := $(JAVA_TOOL_OPTIONS)
endif
export JAVA_TOOL_OPTIONS := $(strip $(ORIG_JAVA_TOOL_OPTIONS) \
  -Djava.awt.headless=true \
  '-Dsun.java2d.fontpath=append:./fonts')

# Files starting with "_" are shared helpers, not themes.
THEMES   := $(sort $(filter-out _%,$(basename $(notdir $(wildcard themes/*.puml)))))
DIAGRAMS := $(wildcard diagrams/*.puml)
OUT_DIR  := build/$(THEME)
OUTPUTS  := $(DIAGRAMS:diagrams/%.puml=$(OUT_DIR)/%.$(FORMAT))

# The theme's font: its own $FONT_NAME, or else the default in _modern.puml.
THEME_FONT := $(shell sed -n 's/^!\$$FONT_NAME ?*= "\(.*\)"/\1/p' \
  themes/$(THEME).puml themes/_modern.puml | head -n 1)
GOOGLE_FONTS_CSS := https://fonts.googleapis.com/css2?family=$(subst $(space),+,$(THEME_FONT)):ital,wght@0,400;1,400&family=$(subst $(space),+,$(THEME_FONT)):ital,wght@0,700;1,700&display=swap
THEME_FONT_CSS := fonts/$(subst $(space),-,$(THEME_FONT)).css

ifeq ($(filter $(THEME),$(THEMES)),)
$(error Unknown theme "$(THEME)". Available themes: $(THEMES))
endif

.DELETE_ON_ERROR:
.PHONY: all all-themes list-themes check-fonts install-fonts clean $(THEMES:%=theme-%)

all: $(OUTPUTS)

# PlantUML resolves a relative -o against the source file, hence $(CURDIR).
# The output is named after the source file, so keep a bare @startuml there.
$(OUT_DIR)/%.$(FORMAT): diagrams/%.puml $(wildcard themes/_*.puml lang/*.puml) themes/modern.puml themes/$(THEME).puml $(FONTS) $(THEME_FONT_CSS) | check-fonts
	@mkdir -p $(@D)
	$(PLANTUML) -charset UTF-8 -t$(FORMAT) -DTHEME=$(THEME) -o "$(CURDIR)/$(@D)" $<
ifeq ($(FORMAT)-$(GOOGLE_FONTS),svg-yes)
	@perl -0pi -e \
	  's{(<svg\b[^>]*>)}{open(my $$f, "$(THEME_FONT_CSS)") or die "$(THEME_FONT_CSS): $$!";local $$/; "$$1<style><![CDATA[".<$$f>."]]></style>"}e' $@
endif

all-themes: $(THEMES:%=theme-%)

# The fonts are checked here once, so the theme builds skip it.
$(THEMES:%=theme-%): theme-%: check-fonts
	@$(MAKE) --no-print-directory all THEME=$* FONTS_CHECKED=1

# CSS file to inject into SVG: Google Fonts' CSS, changed so that browsers use
# an installed copy of each face first. local() needs the face's own full name
# or PostScript name, such as "Inter Bold Italic" or "Inter-BoldItalic", so
# each block gets the names of its own style and weight.
$(THEME_FONT_CSS):
	curl -sfL '$(GOOGLE_FONTS_CSS)' -o $@.tmp
	awk -v family='$(THEME_FONT)' ' \
	  /font-style:/  { italic = /italic/ } \
	  /font-weight:/ { bold = /700/ } \
	  /src:/ { \
	    style = bold ? (italic ? "Bold Italic" : "Bold") : (italic ? "Italic" : "Regular"); \
	    ps = family "-" style; gsub(/ /, "", ps); \
	    sub(/src: /, "src: local(\"" family " " style "\"), local(\"" ps "\"), "); \
	  } \
	  { print }' $@.tmp > $@
	@rm -f $@.tmp

# Check, once per make command, that PlantUML draws with every bundled font.
# fonts/fonts-check.puml draws a test word in each font, in a single PlantUML
# run. A font PlantUML cannot load measures like the default font, so a width
# that appears twice means a font is missing.
check-fonts:
ifndef FONTS_CHECKED
	@if $(PLANTUML) -pipe -tsvg < fonts/fonts-check.puml \
	    | grep -o 'textLength="[^"]*"' | sort | uniq -d | grep -q .; then \
	  echo "PlantUML cannot load all the fonts. Run: make install-fonts"; exit 1; \
	fi
endif

list-themes:
	@printf '%s\n' $(THEMES)

# Install the fonts for the current user, so browsers and other apps can show the
# SVGs with them. PlantUML itself does not need this: it reads fonts/ directly.
# Windows: run from Git Bash, MSYS2 or Cygwin. The fonts are also registered,
# which Windows needs for fonts installed per user. Restart open apps to see them.
install-fonts:
	@set -e; \
	system=$$(uname -s); \
	case "$$system" in \
	  Darwin) dir="$$HOME/Library/Fonts";; \
	  Linux|*BSD) dir="$${XDG_DATA_HOME:-$$HOME/.local/share}/fonts";; \
	  MINGW*|MSYS*|CYGWIN*) dir="$$(cygpath -u "$$LOCALAPPDATA")/Microsoft/Windows/Fonts";; \
	  *) echo "install-fonts: unsupported system $$system"; exit 1;; \
	esac; \
	mkdir -p "$$dir"; \
	for font in $(FONTS); do \
	  name=$$(basename "$$font"); \
	  cmp -s "$$font" "$$dir/$$name" || cp "$$font" "$$dir/$$name"; \
	  case "$$system" in MINGW*|MSYS*|CYGWIN*) \
	    case "$$name" in *.otf) type=OpenType;; *) type=TrueType;; esac; \
	    MSYS2_ARG_CONV_EXCL='*' reg add \
	      'HKCU\Software\Microsoft\Windows NT\CurrentVersion\Fonts' \
	      /v "$${name%.*} ($$type)" /t REG_SZ \
	      /d "$$(cygpath -w "$$dir/$$name")" /f > /dev/null;; \
	  esac; \
	done; \
	if command -v fc-cache > /dev/null; then fc-cache -f "$$dir"; fi; \
	echo "Fonts installed in $$dir"

clean:
	rm -rf build
