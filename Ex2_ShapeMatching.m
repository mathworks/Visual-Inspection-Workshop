%[text] # Detect, Localize, and Measure Industrial Parts with Shape Matching
%[text] This example shows a workflow for detecting metal parts with shape-based matching and then converting those detections into calibrated, real-world measurements:
%[text] 1. Leveraging **image rectification** with known camera calibration to return measurements directly in millimeters.
%[text] 2. **Shape models** to recover the pose of each part despite multiple instances and placements (e.g. translation, orientation).
%[text] 3. **Edge-aware measurement tools** such as `uicaliper`, `uifitangle,` and `uifitcircle` snap to the local edges in the search image instead of reusing template points. \
%%
%[text:tableOfContents]{"heading":"Table of Contents"}
%%
%[text] ## 1. Data Setup
%[text] ### Load Data and Calibrated World Coordinates
%[text] The MetalEdge data set already contains rectified images of three part classes: a flat plate, a notched plate, and a plate with holes. The checkerboard image and saved camera parameters provide the mapping from pixels into millimeters for the corresponding imaging setup.
%[text] Load dataset if it hasn't already been loaded.
if isfolder("MetalEdge")
    disp("The MetalEdge dataset already exists in this directory.");
else
    zipFile = matlab.internal.examples.downloadSupportFile("visualinspection","data/MetalEdge.zip");
    unzip(zipFile,pwd);
end
%[text] Use `imageDatastore` to handle and apply operations easily to the image dataset.
imageDir = fullfile("MetalEdge","SearchImagesRectified");
%[text] <u>**TODO**</u>**:** Make an `imageDatastore` with the `imageDir` directory. 
%[text] ```matlabCodeExample
%[text] Example: imageDatastore(myImageDirectory)
%[text] ```
% searchImageDatastore = missingCode(myImageDirectory);

[~,filenamesstr,~] = fileparts(string(searchImageDatastore.Files));
%[text] Apply known calibration and compute rectification map we can apply to all subsequent images taken with the same camera setup.
calibrationData = load("Data/cameraParamsCorrectedScale.mat");
checkerboardIm = imread("Data/CheckerboardImage.jpg");
[imagePoints,~] = detectCheckerboardPoints(checkerboardIm);
mmPerInch = 25.4; % Known conversion factor
worldPoints = calibrationData.cameraParams.WorldPoints * mmPerInch;
camExtrinsics = estimateExtrinsics(imagePoints,worldPoints,calibrationData.cameraParams.Intrinsics);
[~,Rout] = imageToWorldPlane(checkerboardIm,calibrationData.cameraParams.Intrinsics,camExtrinsics);
rectifyMap = imageToWorldPlaneMapping(calibrationData.cameraParams.Intrinsics,camExtrinsics);
disp("Image and calibration data loaded successfully. Rectification map calculated.")
%%
%[text] ### Preview Rectified Search Data Images
%[text] <u>**TODO**</u>**:** Preview image thumbnails using the method `montage` of the `searchImageDatastore`. 
%[text] ```matlabCodeExample
%[text] Example: montage(myImageDatastore)
%[text] ```
% missingCode(myImageDatastore)
%%
%[text] Browse individual images within the dataset.
imageIndex = 12; %[control:spinner:72f6]{"position":[14,16]}
imshow(readimage(searchImageDatastore,imageIndex));
title(filenamesstr(imageIndex))
%%
%[text] ## 2. Create Shape Models for the Three Part Classes
%[text] Load our three reference images. Each model is learned from a single template image and then reused across the search set.
templateDir = fullfile("MetalEdge","TemplatesRectified");
templateFiles = struct( ...
    FlatPlate=fullfile(templateDir,"snapshot18.png"), ...
    NotchPlate=fullfile(templateDir,"snapshot14.png"), ...
    HolesPlate=fullfile(templateDir,"snapshot15.png"));

montage({templateFiles.FlatPlate,templateFiles.NotchedPlate,templateFiles.PlateWithHoles},"Size",[1 3],"BorderSize",5,"BackgroundColor","white")
%[text] <u>**TODO**</u>**:** Interactively crop the areas of interest for each plate.  
cropNewTemplate = true; %[control:checkbox:0c1e]{"position":[19,23]}
flatPlate = selectTemplate(templateFiles.FlatPlate,"FlatPlate",cropNewTemplate);
notchPlate = selectTemplate(templateFiles.NotchPlate,"NotchPlate",cropNewTemplate);
holesPlate = selectTemplate(templateFiles.HolesPlate,"HolesPlate",cropNewTemplate);
%[text] Generate the template based on the cropped region. 
modelFlatPlate = shapemodel(flatPlate,ClassName="FlatPlate",GradientThreshold=[0.03 0.06]);
modelNotchPlate = shapemodel(notchPlate,ClassName="NotchPlate",GradientThreshold=[0.03 0.06]);
modelHolesPlate = shapemodel(holesPlate,ClassName="HolesPlate",GradientThreshold=[0.03 0.06]);
%%
%[text] <u>**TODO**</u>**:** Visualize the resulting templates using the `show` command on each.
%[text] %[text:anchor:TMP_1942] **Flat Plate Model**
% missingCode(modelFlatPlate);
%[text] **Notch Plate Model**
% missingCode(modelNotchPlate);
%[text] **Holes Plate Model**
% missingCode(modelHolesPlate);
%%
%[text] ## 3. Define Measurement Seeds on the Template Images
%[text] Each measurement is defined once on a calibrated template image, stored relative to the corresponding shape-model origin, and then transferred to every detected instance for a corresponding new measurement.
%[text] ### Flat Plate - Width Measurement with `uicaliper`
newFig = figure(Visible="on"); newViewer = viewer2d(newFig); % Put figure in separate window
%[text] Plot the rectified image and set the uicaliper reference position to measure the width of the flat plate template.
hFlatPlateTemplate = imageshow(flatPlate,Transformation=Rout,Parent=newViewer);
hFlatPlateTemplate.Parent.SpatialUnits = "mm";
hFlatPlateTemplate.Parent.Title = "Place the uicaliper and adjust as needed. Click the Done button when done.";
%[text] <u>**TODO**</u>**:** Use the [`uicaliper`](https://www.mathworks.com/help/visual-inspection/ref/uicaliper.html) command on `hFlatPlateTemplate` with the additional arguments:
%[text] - Width = 20
%[text] - GradientThreshold = 0.05
%[text] - EdgeTransition = "both"  \
% mycaliper = missingCode(missingArg1,missingArg2=?,missingArg3=?,missingArg4=?)

waitForInteractiveClick(newFig);
%[text] Store the caliper position in world units relative to the shape template.
flatPlateWidthReferencePosition = mycaliper.Position;
close(newFig)

flatPlateReference = createPointReference(modelFlatPlate,Rout,flatPlateWidthReferencePosition);
%%
%[text] ### Notch Plate - Angle Measurement with `uifitangle`
%[text] Plot the rectified image and set the `uifitangle` position to measure the angle of the upper right corner of the notch plate template.
newFig = figure(Visible="on"); newViewer = viewer2d(newFig); % Put figure in separate window
hNotchPlateTemplate = imageshow(notchPlate,Transformation=Rout,Parent=newViewer);
hNotchPlateTemplate.Parent.SpatialUnits = "mm";
hNotchPlateTemplate.Parent.Title = "Place angle with 3 points: (1) Vertex (2) 1st Ray Point (3) 2rd Ray Point.";
%[text] <u>**TODO**</u>**:** Use the [`uifitangle`](https://www.mathworks.com/help/visual-inspection/ref/uifitangle.html) command on `hNotchPlateTemplate` with the additional argument:
%[text] - Snap = true \
% myangle = missingCode(missingArg1,missingArg2=?)

waitForInteractiveClick(newFig);
%[text] Store the `uifitangle` position in world units relative to the shape template.
notchPlateAngleReferencePosition = myangle.Position;
close(newFig)

notchPlateReference = createPointReference(modelNotchPlate,Rout,notchPlateAngleReferencePosition);
%%
%[text] ### Holes Plate - Radii Measurement with `uifitcircle`
%[text] For the holes plate, the initial circle positions can be fully automated using the `imfindcircles` functionality. 
%[text] <u>**TODO**</u>**:** Use the [`imfindcircles`](https://www.mathworks.com/help/images/ref/imfindcircles.html) command on `holesPlate` with the additional arguments:
%[text] - radiusRange = \[15 20\]
%[text] - ObjectPolarity = "dark"
%[text] - Sensitivity = 0.85 \
% radiusRange = [? ?];
% [centers,radii] = missingCode(holesPlate,radiusRange,missingArg3=?,missingArg4=?);
%[text] Save the circle locations in world units relative to the shape template.
radiusWorld = radii * Rout.PixelExtentInWorldX;
[worldCentersX,worldCentersY] = intrinsicToWorld(Rout,centers(:,1),centers(:,2));
holesPlateCentersInMM = [worldCentersX worldCentersY];
holesPlateReference = createCircleReference(modelHolesPlate,Rout,holesPlateCentersInMM,radiusWorld);
%[text] Visualize results, and measure the circle radii using `uifitcircle`, which can auto-snap to the circle edges. 
hHolesPlateTemplate = imageshow(holesPlate,Transformation=Rout);
hHolesPlateTemplate.Parent.SpatialUnits = "mm";
for holeIdx = 1:size(holesPlateReference.CircleTemplatePositions,1)
%[text] <u>**TODO**</u>**:** Fill in the [`uifitcircle`](https://www.mathworks.com/help/visual-inspection/ref/uifitcircle.html) command below and set the last argument to allow for auto-snap.
%[text] - Snap = true \
    % missingCommand(hHolesPlateTemplate,Position=holesPlateReference.CircleTemplatePositions(holeIdx,:),missingArg3=?);
end
%%
%[text] ## 4. Shape Match and Transfer Measurements to New Image
%[text] ### Transfer a Caliper Measurement and Measure Flat Plate Width in Millimeters with `uicaliper`
%[text] The flat-plate width is the simplest case: use `matchshape` to recover pose, transfer the reference caliper, and measure in millimeters on the rectified image. 
searchImage = imread(fullfile(imageDir,filenamesstr(1)+".png")); %[control:dropdown:44b0]{"position":[40,55]}
%[text] <u>**TODO**</u>**:** Use the [`matchshape`](https://www.mathworks.com/help/visual-inspection/ref/uifitcircle.html) function with `modelFlatePlate` and `searchImage` and the following additional arguments:
%[text] - MaxMatches = 5
%[text] - ScoreThreshold = 0.7 \
% flatPlateMatches = missingCode(modelFlatPlate,searchImage,missingArg3=?,missingArg4=?);

hFlatPlateSearchMeasurement = imageshow(searchImage,Transformation=Rout);
hFlatPlateSearchMeasurement.Parent.SpatialUnits = "mm";
hFlatPlateSearchMeasurement.Parent.Title = "Match(es) Found: " + string(height(flatPlateMatches));
for matchIdx = 1:height(flatPlateMatches)
    tform = convertMatchTransformToWorld(flatPlateMatches(matchIdx).ModelOriginTransformation,Rout);
    caliperPosition = transformPointsForward(tform,flatPlateReference.RelativeToModelOrigin);
   
%[text] <u>**TODO**</u>**:** We will use the `uicaliper` again, but this time, instead of placing it interactively, we will specify its location with the Position argument:
%[text] - Position = caliperPosition
%[text] - Width = 20
%[text] - GradientThreshold = 0.05
%[text] - EdgeTransition = "both"  \
    % missingCode(hFlatPlateSearchMeasurement,missingArg2=?,missingArg3=?,missingArg4=?,missingArg=5?);
end
%%
%[text] ### Transfer Angle Seed Points and Snap to Notch Plate Corner with `fitangle`
%[text] The `uifitangle` reference position (three points defining vertex, first ray point, and second ray point) can similarly be transferred and act as initialization points for the automated edge snapping algorithm to measure the angled notch plate corner in the search image. 
searchImage = imread(fullfile(imageDir,filenamesstr(34)+".png")); %[control:dropdown:96de]{"position":[40,56]}
notchPlateMatches = matchshape(modelNotchPlate,searchImage,MaxMatches=5,ScoreThreshold=0.7);

hNotchPlateSearchMeasurement = imageshow(searchImage,Transformation=Rout);
hNotchPlateSearchMeasurement.Parent.SpatialUnits = "mm";
hNotchPlateSearchMeasurement.Parent.Title = "Match(es) Found: " + string(height(notchPlateMatches));
for matchIdx = 1:height(notchPlateMatches)
    tform = convertMatchTransformToWorld(notchPlateMatches(matchIdx).ModelOriginTransformation,Rout);
    anglePosition = transformPointsForward(tform,notchPlateReference.RelativeToModelOrigin);

%[text] <u>**TODO**</u>**:** Use the `uifitangle` function, this time passing the `anglePosition` reference seed locations we set before.
%[text] - Position = anglePosition
%[text] - Snap = true \
    % missingCode(hNotchPlateSearchMeasurement,missingArg2=?,missingArg3=?);
end
%%
%[text] ### Transfer Circle Seed Points and Snap to Hole Boundaries with `fitcircle`
%[text] For the plate with holes, the reference circle centers and radii are transferred from the template pose to the detected pose. `uifitcircle` then refines each hole directly from the edge data in the search image.
searchImage = imread(fullfile(imageDir,filenamesstr(6)+".png")); %[control:dropdown:8ab2]{"position":[40,55]}
holesPlateMatches = matchshape(modelHolesPlate,searchImage,MaxMatches=5,ScoreThreshold=0.7);

hHolesPlateSearchMeasurement = imageshow(searchImage,Transformation=Rout);
hHolesPlateSearchMeasurement.Parent.SpatialUnits = "mm";
hHolesPlateSearchMeasurement.Parent.Title = "Match(es) Found: " + string(height(holesPlateMatches));
for matchIdx = 1:height(holesPlateMatches)
    tform = convertMatchTransformToWorld(holesPlateMatches(matchIdx).ModelOriginTransformation,Rout);
    circleCenters = transformPointsForward(tform,holesPlateReference.CircleCentersRelativeToModelOrigin);
    circleRadii = transformCircleRadii(tform,...
        holesPlateReference.CircleCentersRelativeToModelOrigin,...
        holesPlateReference.CircleRadiiInMM);
    for holeIdx = 1:size(circleCenters,1)
%[text] <u>**TODO**</u>**:** Use the `uifitcircle` function with auto-snap.
%[text] - Snap = true \
        % missingCode(hHolesPlateSearchMeasurement,Position=[circleCenters(holeIdx,:),circleRadii(holeIdx)],missingArg3=?);
    end
end
%%
%[text] ## 5. Run Batch Measurements Across the Search Set
%[text] We can now adapt the algorithms used above for batch-processing. 
%[text] The helper function `measureFlatPlateWidths` uses the `caliper` function (`uicaliper` function's programmatic counterpart). 
flatPlateMeasurementResults = measureDatastore(searchImageDatastore,filenamesstr,...
    @(im) measureFlatPlateWidths(im,Rout,modelFlatPlate,flatPlateReference));
plotMeasurementSummary(flatPlateMeasurementResults.WidthInMM,...
    "Detected Flat Plate","Width (mm)","Flat Plate Width Measurements");
%[text] Similarly, the helper function `measureNotchPlateAngles` uses the `fitangle` function instead of `uifitangle`.
notchPlateMeasurementResults = measureDatastore(searchImageDatastore,filenamesstr,...
    @(im) measureNotchPlateAngles(im,Rout,modelNotchPlate,notchPlateReference));
plotMeasurementSummary(notchPlateMeasurementResults.AngleInDegrees,...
    "Detected Notched Plate","Angle (degrees)","Notched Plate Angle Measurements");
%[text] Finally, `measureHolesPlateDiameters` utilizes the `fitcircle` function instead of `uifitcircle`.
holesPlateMeasurementResults = measureDatastore(searchImageDatastore,filenamesstr,...
    @(im) measureHolesPlateDiameters(im,Rout,modelHolesPlate,holesPlateReference,0.7));

smallHoleMeasurements = holesPlateMeasurementResults(holesPlateMeasurementResults.HoleType=="Small",:);
largeHoleMeasurements = holesPlateMeasurementResults(holesPlateMeasurementResults.HoleType=="Large",:);

plotMeasurementSummary(smallHoleMeasurements.RadiusInMM,...
    "Detected Small Hole","Radius (mm)","Small-Hole Radius Measurements");
plotMeasurementSummary(largeHoleMeasurements.RadiusInMM,...
    "Detected Large Hole","Radius (mm)","Large-Hole Radius Measurements");
%%
%[text] ## Bonus: Match Multiple Part Classes in One Search Image
%[text] A single search image can be tested against all three models, which is useful when the scene can contain different part classes at once.
multiClassImage = imread(fullfile(imageDir,"snapshot125.png"));

modelsToSearch = [modelNotchPlate,modelHolesPlate,modelFlatPlate];
matches = matchshape(modelsToSearch,multiClassImage,MaxMatches=4,ScoreThreshold=0.7);
showmatches(modelsToSearch,matches,multiClassImage,DisplayClassName=true);
%%
%[text] ## Bonus: Circle Fitting Still Works with Partial Occlusion
%[text] The transferred circle seeds still provide reliable initialization when part of a hole boundary is obscured.
%[text] <u>**TODO**</u>**:** Change the `ScoreThreshold` value (sT) to allow matchshape to reliably detect the occluded Holes Plate.
%[text] Hint: In all previous sections, we used 0.7 as the score threshold for `matchshape`, but for occluded shapes where less of a template is visible, we may want to decrease this value.
sT = 0.4; % Score Threshold %[control:slider:2297]{"position":[6,9]}
occludedImage = imread(fullfile(imageDir,"snapshot138.png"));
occludedHoleMatches = matchshape(modelHolesPlate,occludedImage,MaxMatches=5,ScoreThreshold=sT);
%[text] View measurement results.
showOccludedImage = imageshow(occludedImage,Transformation=Rout); %[output:64957f1a]
showOccludedImage.Parent.SpatialUnits = "mm";
showOccludedImage.Parent.Title = "Match(es) Found: " + string(height(occludedHoleMatches));
numLabels = height(occludedHoleMatches) * size(holesPlateReference.CircleCentersRelativeToModelOrigin,1);
labelCentersInMM = zeros(numLabels,2);
labelStrings = cell(numLabels,1);
labelCount = 0;

for matchIdx = 1:height(occludedHoleMatches) %[output:group:4a7bfebb]
    tform = convertMatchTransformToWorld(occludedHoleMatches(matchIdx).ModelOriginTransformation,Rout);
    circleCenters = transformPointsForward(tform,holesPlateReference.CircleCentersRelativeToModelOrigin);
    circleRadii = transformCircleRadii(tform,holesPlateReference.CircleCentersRelativeToModelOrigin,holesPlateReference.CircleRadiiInMM);
    for holeIdx = 1:size(circleCenters,1)
        fittedCircle = uifitcircle(showOccludedImage,Position=[circleCenters(holeIdx,:),circleRadii(holeIdx)],Snap=true); %[output:64957f1a]
        labelCount = labelCount + 1;
        labelCentersInMM(labelCount,:) = fittedCircle.Position(1:2);
        labelStrings{labelCount,1} = num2str(holeIdx);
    end
end %[output:group:4a7bfebb]
%%
%[text] *Copyright 2026 The MathWorks, Inc.*

%[appendix]{"version":"1.0"}
%---
%[metadata:view]
%   data: {"layout":"inline","rightPanelPercent":20}
%---
%[control:spinner:72f6]
%   data: {"defaultValue":1,"label":"Spinner","max":38,"min":1,"run":"Section","runOn":"ValueChanging","step":1}
%---
%[control:checkbox:0c1e]
%   data: {"defaultValue":false,"label":"drawNewTemplate","run":"Section"}
%---
%[control:dropdown:44b0]
%   data: {"defaultValue":"filenamesstr(5)","itemLabels":["snapshot111","snapshot112","snapshot113","snapshot114","snapshot115","snapshot116","snapshot117","snapshot118","snapshot119","snapshot120","snapshot121","snapshot122","snapshot123","snapshot124","snapshot125","snapshot126","snapshot127","snapshot128","snapshot129","snapshot130","snapshot131","snapshot132","snapshot133","snapshot134","snapshot135","snapshot136","snapshot137","snapshot138","snapshot139","snapshot140","snapshot141","snapshot142","snapshot143","snapshot144","snapshot145","snapshot146","snapshot147","snapshot148"],"items":["filenamesstr(1)","filenamesstr(2)","filenamesstr(3)","filenamesstr(4)","filenamesstr(5)","filenamesstr(6)","filenamesstr(7)","filenamesstr(8)","filenamesstr(9)","filenamesstr(10)","filenamesstr(11)","filenamesstr(12)","filenamesstr(13)","filenamesstr(14)","filenamesstr(15)","filenamesstr(16)","filenamesstr(17)","filenamesstr(18)","filenamesstr(19)","filenamesstr(20)","filenamesstr(21)","filenamesstr(22)","filenamesstr(23)","filenamesstr(24)","filenamesstr(25)","filenamesstr(26)","filenamesstr(27)","filenamesstr(28)","filenamesstr(29)","filenamesstr(30)","filenamesstr(31)","filenamesstr(32)","filenamesstr(33)","filenamesstr(34)","filenamesstr(35)","filenamesstr(36)","filenamesstr(37)","filenamesstr(38)"],"itemsVariable":"filenamesstr","label":"Search image","run":"Section"}
%---
%[control:dropdown:96de]
%   data: {"defaultValue":"filenamesstr(29)","itemLabels":["snapshot111","snapshot112","snapshot113","snapshot114","snapshot115","snapshot116","snapshot117","snapshot118","snapshot119","snapshot120","snapshot121","snapshot122","snapshot123","snapshot124","snapshot125","snapshot126","snapshot127","snapshot128","snapshot129","snapshot130","snapshot131","snapshot132","snapshot133","snapshot134","snapshot135","snapshot136","snapshot137","snapshot138","snapshot139","snapshot140","snapshot141","snapshot142","snapshot143","snapshot144","snapshot145","snapshot146","snapshot147","snapshot148"],"items":["filenamesstr(1)","filenamesstr(2)","filenamesstr(3)","filenamesstr(4)","filenamesstr(5)","filenamesstr(6)","filenamesstr(7)","filenamesstr(8)","filenamesstr(9)","filenamesstr(10)","filenamesstr(11)","filenamesstr(12)","filenamesstr(13)","filenamesstr(14)","filenamesstr(15)","filenamesstr(16)","filenamesstr(17)","filenamesstr(18)","filenamesstr(19)","filenamesstr(20)","filenamesstr(21)","filenamesstr(22)","filenamesstr(23)","filenamesstr(24)","filenamesstr(25)","filenamesstr(26)","filenamesstr(27)","filenamesstr(28)","filenamesstr(29)","filenamesstr(30)","filenamesstr(31)","filenamesstr(32)","filenamesstr(33)","filenamesstr(34)","filenamesstr(35)","filenamesstr(36)","filenamesstr(37)","filenamesstr(38)"],"itemsVariable":"filenamesstr","label":"Search image","run":"Section"}
%---
%[control:dropdown:8ab2]
%   data: {"defaultValue":"filenamesstr(29)","itemLabels":["snapshot111","snapshot112","snapshot113","snapshot114","snapshot115","snapshot116","snapshot117","snapshot118","snapshot119","snapshot120","snapshot121","snapshot122","snapshot123","snapshot124","snapshot125","snapshot126","snapshot127","snapshot128","snapshot129","snapshot130","snapshot131","snapshot132","snapshot133","snapshot134","snapshot135","snapshot136","snapshot137","snapshot138","snapshot139","snapshot140","snapshot141","snapshot142","snapshot143","snapshot144","snapshot145","snapshot146","snapshot147","snapshot148"],"items":["filenamesstr(1)","filenamesstr(2)","filenamesstr(3)","filenamesstr(4)","filenamesstr(5)","filenamesstr(6)","filenamesstr(7)","filenamesstr(8)","filenamesstr(9)","filenamesstr(10)","filenamesstr(11)","filenamesstr(12)","filenamesstr(13)","filenamesstr(14)","filenamesstr(15)","filenamesstr(16)","filenamesstr(17)","filenamesstr(18)","filenamesstr(19)","filenamesstr(20)","filenamesstr(21)","filenamesstr(22)","filenamesstr(23)","filenamesstr(24)","filenamesstr(25)","filenamesstr(26)","filenamesstr(27)","filenamesstr(28)","filenamesstr(29)","filenamesstr(30)","filenamesstr(31)","filenamesstr(32)","filenamesstr(33)","filenamesstr(34)","filenamesstr(35)","filenamesstr(36)","filenamesstr(37)","filenamesstr(38)"],"itemsVariable":"filenamesstr","label":"Search image","run":"Section"}
%---
%[control:slider:2297]
%   data: {"defaultValue":0.7,"label":"sT","max":1,"min":0,"run":"Section","runOn":"ValueChanging","step":0.1}
%---
%[output:64957f1a]
%   data: {"dataType":"image","outputData":{"dataUri":"data:image\/png;base64,iVBORw0KGgoAAAANSUhEUgAAArwAAAINCAYAAADcLKyTAAAQAElEQVR4AezWWZYbx64FUK47\/+n6+z3LclMqsVhIZjQAYntZEhtkBLDBj\/O\/P\/744\/\/8YeA34DfgN+A34DfgN+A34DfQ9Tfwv4f\/CBAgQODxeEAgQIAAga4CAm\/XzZqLAAECBAgQIPCOQMNnBN6GSzUSAQIECBAgQIDAfwIC738WXhEgEBdQSYAAAQIEyggIvGVWpVECBAgQIEAgn4COKggIvBW2pEcCBAgQIECAAIG3BQTet+k8SCAuoJIAAQIECBDYJyDw7rN3MwECBAgQOE3AvAS2CAi8W9hdSoAAAQIECBAgsEpA4F0l7Z64gEoCBAgQIECAwEABgXcgpqMIECBAgMBIAWcRIDBGQOAd4+gUAgQIECBAgACBpAICb9LFxNtSSYAAAQIECBAg8EpA4H2l4zsCBAgQqCOgUwIECHwhIPB+AeNjAgQIECBAgACBHgKnBd4eWzMFAQIECBAgQIBAWEDgDVMpJECAQCcBsxAgQOAcAYH3nF2blAABAgQIECBwpMDLwHukiKEJECBAgAABAgRaCQi8rdZpGAIEJgk4lgABAgQKCwi8hZendQIECBAgQIDAWoGatwm8NfemawIECBAgQIAAgaCAwBuEUkaAQFxAJQECBAgQyCQg8Gbahl4IECBAgACBTgJmSSIg8CZZhDYIECBAgAABAgTmCAi8c1ydSiAuoJIAAQIECBCYKiDwTuV1OAECBAgQIBAVUEdgloDAO0vWuQQIECBAgAABAikEBN4Ua9BEXEAlAQIECBAgQOCagMB7zUs1AQIECBDIIaALAgTCAgJvmEohAQIECBAgQIBARQGBt+LW4j2rJECAAAECBAgcLyDwHv8TAECAAIETBMxIgMDJAgLvyds3OwECBAgQIEDgAAGB98OSvSRAgAABAgQIEOgnIPD226mJCBAgcFfA8wQIEGglIPC2WqdhCBAgQIAAAQIEPgu8H3g\/n+Q9AQIECBAgQIAAgYQCAm\/CpWiJAIFaArolQIAAgdwCAm\/u\/eiOAAECBAgQIFBFIG2fAm\/a1WiMAAECBAgQIEBghIDAO0LRGQQIxAVUEiBAgACBxQIC72Jw1xEgQIAAAQIEfgj4s05A4F1n7SYCBAgQIECAAIENAgLvBnRXEogLqCRAgAABAgTuCgi8dwU9T4AAAQIECMwXcAOBGwIC7w08jxIgQIAAAQIECOQXEHjz70iHcQGVBAgQIECAAIHfBATe30h8QIAAAQIEqgvonwCBjwIC70cNrwkQIECAAAECBNoJCLztVhofSCUBAgQIECBA4AQBgfeELZuRAAECBF4J+I4AgeYCAm\/zBRuPAAECBAgQIHC6gMAb\/QWoI0CAAAECBAgQKCkg8JZcm6YJECCwT8DNBAgQqCYg8FbbmH4JECBAgAABAgQuCUwKvJd6UEyAAAECBAgQIEBgmoDAO43WwQQIEHg8HhAIECBAYLuAwLt9BRogQIAAAQIECPQX2DmhwLtT390ECBAgQIAAAQLTBQTe6cQuIEAgLqCSAAECBAiMFxB4x5s6kQABAgQIECBwT8DTQwUE3qGcDiNAgAABAgQIEMgmIPBm24h+CMQFVBIgQIAAAQIBAYE3gKSEAAECBAgQyCygNwKvBQTe1z6+JUCAAAECBAgQKC4g8BZfoPbjAioJECBAgACBMwUE3jP3bmoCBAgQOFfA5ASOExB4j1u5gQkQIECAAAECZwkIvGftOz6tSgIECBAgQIBAEwGBt8kijUGAAAECcwScSoBAfQGBt\/4OTUCAAAECBAgQIPBCQOB9gRP\/SiUBAgQIECBAgEBWAYE362b0RYAAgYoCeiZAgEBCAYE34VK0RIAAAQIECBAgME5gR+Ad172TCBAgQIAAAQIECHwjIPB+A+RrAgQIzBNwMgECBAisEBB4Vyi7gwABAgQIECBA4GuByd8IvJOBHU+AAAECBAgQILBXQODd6+92AgTiAioJECBAgMBbAgLvW2weIkCAAAECBAjsEnDvVQGB96qYegIECBAgQIAAgVICAm+pdWmWQFxAJQECBAgQIPBTQOD96eBvAgQIECBAoKeAqQg8BF4\/AgIECBAgQIAAgdYCAm\/r9RouLKCQAAECBAgQaCsg8LZdrcEIECBAgMB1AU8Q6Cgg8HbcqpkIECBAgAABAgT+FRB4\/6XwIi6gkgABAgQIECBQR0DgrbMrnRIgQIBANgH9ECBQQkDgLbEmTRIgQIAAAQIECLwrIPC+Kxd\/TiUBAgQIECBAgMBGAYF3I76rCRAgcJaAaQkQILBHQODd4+5WAgQIECBAgACBRQLpAu+iuV1DgAABAgQIECBwiIDAe8iijUmAQDkBDRMgQIDAIAGBdxCkYwgQIECAAAECBGYI3D9T4L1v6AQCBAgQIECAAIHEAgJv4uVojQCBuIBKAgQIECDwlYDA+5WMzwkQIECAAAEC9QR0\/ERA4H2C4iMCBAgQIECAAIE+AgJvn12ahEBcQCUBAgQIEDhIQOA9aNlGJUCAAAECBH4V8O4MAYH3jD2bkgABAgQIECBwrIDAe+zqDR4XUEmAAAECBAhUFhB4K29P7wQIECBAYKWAuwgUFRB4iy5O2wQIECBAgAABAjEBgTfmpCouoJIAAQIECBAgkEpA4E21Ds0QIECAQB8BkxAgkEVA4M2yCX0QIECAAAECBAhMERB4p7DGD1VJgAABAgQIECAwV0DgnevrdAIECBCICagiQIDANAGBdxqtgwkQIECAAAECBDII1Aq8GcT0QIAAAQIECBAgUEpA4C21Ls0SIEDgp4C\/CRAgQCAuIPDGrVQSIECAAAECBAjkEgh1I\/CGmBQRIECAAAECBAhUFRB4q25O3wQIxAVUEiBAgMDRAgLv0es3PAECBAgQIHCSwKmzCrynbt7cBAgQIECAAIFDBATeQxZtTAJxAZUECBAgQKCXgMDba5+mIUCAAAECBEYJOKeNgMDbZpUGIUCAAAECBAgQeCYg8D5T8RmBuIBKAgQIECBAILmAwJt8QdojQIAAAQI1BHRJIK+AwJt3NzojQIAAAQIECBAYICDwDkB0RFxAJQECBAgQIEBgtYDAu1rcfQQIECBA4PFgQIDAQgGBdyG2qwgQIECAAAECBNYLCLzrzeM3qiRAgAABAgQIELgtIPDeJnQAAQIECMwWcD4BAgTuCAi8d\/Q8S4AAAQIECBAgkF6gUeBNb61BAgQIECBAgACBDQIC7wZ0VxIgQGCqgMMJECBA4BcBgfcXDm8IECBAgAABAgS6CPwzh8D7j4R\/CRAgQIAAAQIEWgoIvC3XaigCBOICKgkQIECgu4DA233D5iNAgAABAgQIRAQa1wi8jZdrNAIECBAgQIAAgcdD4PUrIEDgioBaAgQIECBQTkDgLbcyDRMgQIAAAQL7BXRQSUDgrbQtvRIgQIAAAQIECFwWEHgvk3mAQFxAJQECBAgQILBfQODdvwMdECBAgACB7gLmI7BVQODdyu9yAgQIECBAgACB2QIC72xh58cFVBIgQIAAAQIEJggIvBNQHUmAAAECBO4IeJYAgbECAu9YT6cRIECAAAECBAgkExB4ky0k3o5KAgQIECBAgACBiIDAG1FSQ4AAAQJ5BXRGgACBbwQE3m+AfE2AAAECBAgQIFBb4JTAW3tLuidAgAABAgQIEHhbQOB9m86DBAgQqCigZwIECJwnIPCet3MTEyBAgAABAgSOEngaeI8SMCwBAgQIECBAgEBrAYG39XoNR4DATQGPEyBAgEADAYG3wRKNQIAAAQIECBCYK1D7dIG39v50T4AAAQIECBAg8I2AwPsNkK8JEIgLqCRAgAABAhkFBN6MW9ETAQIECBAgUFlA78kEBN5kC9EOAQIECBAgQIDAWAGBd6yn0wjEBVQSIECAAAECSwQE3iXMLiFAgAABAgS+EvA5gdkCAu9sYecTIECAAAECBAhsFRB4t\/K7PC6gkgABAgQIECDwnoDA+56bpwgQIECAwB4BtxIgcFlA4L1M5gECBAgQIECAAIFKAgJvpW3Fe1VJgAABAgQIECDwt4DA+zeEfwgQIECgo4CZCBAg8HgIvH4FBAgQIECAAAECrQUE3sfj0XrDhiNAgAABAgQIHC4g8B7+AzA+AQIEPgh4SYAAgZYCAm\/LtRqKAAECBAgQIEDgH4HrgfefJ\/1LgAABAgQIECBAoICAwFtgSVokQCCngK4IECBAoIaAwFtjT7okQIAAAQIECGQVSN+XwJt+RRokQIAAAQIECBC4IyDw3tHzLAECcQGVBAgQIEBgk4DAuwnetQQIECBAgMCZAqZeLyDwrjd3IwECBAgQIECAwEIBgXchtqsIxAVUEiBAgAABAqMEBN5Rks4hQIAAAQIExgs4kcAAAYF3AKIjCBAgQIAAAQIE8goIvHl3o7O4gEoCBAgQIECAwJcCAu+XNL4gQIAAAQLVBPRLgMAzAYH3mYrPCBAgQIAAAQIE2ggIvG1WGR9EJQECBAgQIEDgJAGB96Rtm5UAAQIEPgp4TYDAIQIC7yGLNiYBAgQIECBA4FQBgfe7zfueAAECBAgQIECgtIDAW3p9midAgMA6ATcRIECgqoDAW3Vz+iZAgAABAgQIEAgJDA68oTsVESBAgAABAgQIEFgmIPAuo3YRAQJHCRiWAAECBNIICLxpVqERAgQIECBAgEA\/gQwTCbwZtqAHAgQIECBAgACBaQIC7zRaBxMgEBdQSYAAAQIE5gkIvPNsnUyAAAECBAgQuCageoqAwDuF1aEECBAgQIAAAQJZBATeLJvQB4G4gEoCBAgQIEDggoDAewFLKQECBAgQIJBJQC8EYgICb8xJFQECBAgQIECAQFEBgbfo4rQdF1BJgAABAgQInC0g8J69f9MTIECAwDkCJiVwrIDAe+zqDU6AAAECBAgQOENA4D1jz\/EpVRIgQIAAAQIEmgkIvM0WahwCBAgQGCPgFAIE+ggIvH12aRICBAgQIECAAIEnAgLvE5T4RyoJECBAgAABAgSyCwi82TekPwIECFQQ0CMBAgQSCwi8iZejNQIECBAgQIAAgfsCKwPv\/W6dQIAAAQIECBAgQOCigMB7EUw5AQIE7gs4gQABAgRWCgi8K7XdRYAAAQIECBAg8J\/AolcC7yJo1xAgQIAAAQIECOwREHj3uLuVAIG4gEoCBAgQIHBLQOC9xedhAgQIECBAgMAqAfe8KyDwvivnOQIECBAgQIAAgRICAm+JNWmSQFxAJQECBAgQIPCrgMD7q4d3BAgQIECAQA8BUxD4V0Dg\/ZfCCwIECBAgQIAAgY4CAm\/HrZopLqCSAAECBAgQaC8g8LZfsQEJECBAgMD3AioIdBYQeDtv12wECBAgQIAAAQIPgdeP4IKAUgIECBAgQIBAPQGBt97OdEyAAAECuwXcT4BAKQGBt9S6NEuAAAECBAgQIHBVQOC9KhavV0mAAAECBAgQIJBAQOBNsAQtECBAoLeA6QgQILBXQODdbof\/egAAEABJREFU6+92AgQIECBAgACByQJpAu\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\/RIj\/r5IAAQIECBAgQKCagMBbbWP6JUCAQAYBPRAgQKCQgMBbaFlaJUCAAAECBAgQuC4wM\/Be78YTBAgQIECAAAECBAYLCLyDQR1HgACB3wV8QoAAAQI7BQTenfruJkCAAAECBAicJLBpVoF3E7xrCRAgQIAAAQIE1ggIvGuc3UKAQFxAJQECBAgQGCog8A7ldBgBAgQIECBAYJSAc0YJCLyjJJ1DgAABAgQIECCQUkDgTbkWTRGIC6gkQIAAAQIEXgsIvK99fEuAAAECBAjUENAlgS8FBN4vaXxBgAABAgQIECDQQUDg7bBFM8QFVBIgQIAAAQLHCQi8x63cwAQIECBA4PFgQOAkAYH3pG2blQABAgQIECBwoIDAe+DS4yOrJECAAAECBAjUFxB46+\/QBAQIECAwW8D5BAiUFhB4S69P8wQIECBAgAABAt8JCLzfCcW\/V0mAAAECBAgQIJBQQOBNuBQtESBAoLaA7gkQIJBLQODNtQ\/dECBAgAABAgQIDBbYFngHz+E4AgQIECBAgAABAk8FBN6nLD4kQIDAMgEXESBAgMBkAYF3MrDjCRAgQIAAAQIEIgLzagTeebZOJkCAAAECBAgQSCAg8CZYghYIEIgLqCRAgAABAlcFBN6rYuoJECBAgAABAvsFdHBBQOC9gKWUAAECBAgQIECgnoDAW29nOiYQF1BJgAABAgQIPARePwICBAgQIECgvYABzxYQeM\/ev+kJECBAgAABAu0FBN72KzZgXEAlAQIECBAg0FFA4O24VTMRIECAAIE7Ap4l0ExA4G22UOMQIECAAAECBAj8KiDw\/urhXVxAJQECBAgQIECghIDAW2JNmiRAgACBvAI6I0Agu4DAm31D+iNAgAABAgQIELglIPDe4os\/rJIAAQIECBAgQGCPgMC7x92tBAgQOFXA3AQIEFguIPAuJ3chAQIECBAgQIDASoGcgXelgLsIECBAgAABAgRaCwi8rddrOAIEqgvonwABAgTuCwi89w2dQIAAAQIECBAgMFfg1un\/DwAA\/\/+fJfXrAAAABklEQVQDAETcl7mqOn+lAAAAAElFTkSuQmCC","height":420,"width":560}}
%---
