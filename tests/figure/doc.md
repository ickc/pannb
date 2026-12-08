An image alone in its paragraph, as panclude takes it:

![By the label in the cell's code](#fig-one){include="notebook.ipynb"}

Several from one include, in a div the author wrote, which stays:

::: {#several .figures include="notebook.ipynb"}
![By the cell's identifier](#fig-two){#two width=80%}

![By a tag](#fig-three)

![The format named](#fig-one){type="image/png"}

![The size given here wins](#fig-one){type="image/png" width=30}
:::

What cannot be found is left as it was, with a warning:

::: {include="notebook.ipynb"}
![No such cell](#fig-nothing)

![No image in the cell](#fig-none)

![No such format](#fig-two){type="image/png"}

![An unknown type](#fig-one){type="text/html"}
:::

A notebook included whole, with no image asking for a figure, is not this
filter's:

::: {include="notebook.ipynb"}
An image that names a file is no request: ![a file](picture.png).
:::
