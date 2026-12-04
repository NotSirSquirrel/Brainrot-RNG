# Brainrot models

To give a Brainrot real art, put a Model `.rbxm` file in `BrainrotModels/`. Name it after the Brainrot's `Id`, for example `tung_tung_tung_sahur.rbxm`.
Rojo syncs that folder to `ReplicatedStorage.BrainrotModels`.

To make the file:
1. In Studio, build or import the model.
2. Right-click it and choose **Save to File…**.

The model is used for that Brainrot's companion and roll picture, in place of the built figure.
Brainrots without a model use the built figure from `src/client/BrainrotFigure.luau`.

The figure's front is its -Z side, so make the model face -Z. Keep it about 3 studs tall.
