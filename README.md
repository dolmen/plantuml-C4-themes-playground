# PlantUML C4 Themes Playground

This is [my](https://github.com/dolmen) playground to build PlantUML C4 themes and
tooling. Tooling is necessary to manage fonts and font embedding for portable SVG output (ex: linking to Google Fonts).

## Demo

```console
$ make install-fonts
$ make -B all-themes
$ open build/modern/shop.svg
$ make list-themes
modern
modern-dark
sketch
```

Source diagrams are in the [diagrams/]() directory.

See [Makefile]() for build options.

## Examples

### `modern`

```console
make THEME=modern FORMAT=png
```

![Shop, `modern` theme](build/modern/shop.png)

### `sketch`

```console
make THEME=sketch FORMAT=png
```

![Shop, `sketch` theme](build/sketch/shop.png)

## About tooling

Tooling is provided in the Makefile to:

* headless call of `plantuml` with local fonts from this repo (imported from Google Fonts): installing fonts is not required to build (convenient for CI)
* post-process SVG output of PlantUML to inject CSS for loading fonts from [Google Fonts](https://fonts.google.com/) as a fallback if the font isn't installed.

## License

MIT. See [LICENSE]().

