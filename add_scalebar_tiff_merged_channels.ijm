// Fiji / ImageJ Macro (.ijm)
//
// Semi-manual: Calibrate GLOBAL scale -> choose one file -> inspect -> confirm ->
// burn scalebar -> save
//
// 
// Output: TIFF (always contains the burned scalebar).

macro "Semi-manual: Calibrate Global + Burn Scale Bar on ALL Slices (Guaranteed)" {

    // -------------------------
    // (1) Settings dialog
    // -------------------------
    Dialog.create("Semi-manual Scale Bar (Burn ALL slices)");
    Dialog.addNumber("Objective (10 / 20 / 40 / 63):", 63);
    Dialog.addString("Unit (recommended: micron):", "micron");
    Dialog.addNumber("Known distance to draw on calibrator (in unit):", 100);

    Dialog.addChoice("Scale bar location:",
        newArray("[Lower Right]","[Lower Left]","[Upper Right]","[Upper Left]","[At Selection]"),
        "[Lower Right]"
    );

    Dialog.addNumber("Scale bar height (px):", 5);
    Dialog.addNumber("Scale bar thickness:", 5);
    Dialog.addNumber("Scale bar font size:", 10);

    Dialog.show();

    obj         = Dialog.getNumber();
    unit        = Dialog.getString();
    known       = Dialog.getNumber();
    sbLocation  = Dialog.getChoice();
    sbHeight    = Dialog.getNumber();
    sbThickness = Dialog.getNumber();
    sbFont      = Dialog.getNumber();

    // Objective -> integer scalebar width (micron)
    sbWidth = -1;
    if (obj == 10) sbWidth = 200;
    else if (obj == 20) sbWidth = 100;
    else if (obj == 40) sbWidth = 50;
    else if (obj == 63) sbWidth = 25;
    else exit("Unsupported objective. Use 10, 20, 40, or 63.");

    // -------------------------
    // (2) Calibrate GLOBAL scale
    // -------------------------
    calPath = File.openDialog("Select calibrator (graticule) image for " + obj + "x");
    if (calPath == "") exit("No calibrator selected.");
    open(calPath);

    setTool("line");
    waitForUser("Draw ONE line over EXACTLY " + known + " " + unit + " on the calibrator, then click OK.");

    getLine(x1, y1, x2, y2, lw);
    pixelDist = sqrt((x2-x1)*(x2-x1) + (y2-y1)*(y2-y1));
    if (pixelDist <= 0) exit("Invalid line: length is zero.");

    run("Set Scale...", "distance=" + pixelDist + " known=" + known + " unit=" + unit + " global");
    close();

    print("\\nGLOBAL scale set: " + d2s(known/pixelDist, 8) + " " + unit + "/pixel");
    print("Scale bar width: " + sbWidth + " " + unit + "\\n");

    // -------------------------
    // (3) Repeat: choose file -> inspect -> confirm -> burn ALL slices -> save
    // -------------------------
    setBatchMode(false);
    keepGoing = true;

    while (keepGoing) {

        imgPath = File.openDialog("Select ONE image (Cancel = stop)");
        if (imgPath == "") {
            print("User cancelled. Done.");
            break;
        }

        fileName = File.getName(imgPath);
        dirPath  = substring(imgPath, 0, lengthOf(imgPath) - lengthOf(fileName));
        base     = stripExtension(fileName);

        closeAllImages();
        open(imgPath);

        // Duplicate immediately to detach from Bio-Formats reader-backed data
        run("Duplicate...", "title=WORK duplicate");
        selectWindow("WORK");
        closeOtherThan("WORK");

        // Semi-manual placement / inspection
        if (sbLocation == "[At Selection]") {
            // ROI location is reused for all slices (same XY position)
            waitForUser("Draw ROI where the scale bar should be placed (same position for ALL slices), then click OK.");
            if (selectionType() == -1) {
                print("Skipped (no ROI): " + fileName);
                closeAllImages();
                keepGoing = confirmYesNo("Add new scale for another image?");
                continue;
            }
        } else {
            waitForUser("Inspect WORK. Click OK to proceed to save confirmation.");
        }

        okToSave = confirmYesNo("Is it OK to burn the scale bar into ALL slices and save?");
        if (okToSave) {

            // Burn the scale bar on EVERY slice
            burnScaleBarOnAllSlices(sbWidth, sbHeight, sbThickness, sbFont, sbLocation);

            // Save as TIFF (guaranteed to contain burned pixels on all slices)
            outPath = dirPath + base + "_scaled.tif";
            saveAs("Tiff", outPath);
            print("Saved (burned on all slices): " + outPath);

        } else {
            print("Not saved: " + fileName);
        }

        closeAllImages();
        keepGoing = confirmYesNo("Add new scale for another image?");
        if (!keepGoing) print("Done.");
    }
}


// ------------------------------------------------------------
// Burn scalebar into pixels on EVERY slice of the current image.
// Works for stacks because we loop setSlice(s) and run Scale Bar each time.
//
// Important notes:
// - If your data is a hyperstack (C/Z/T), ImageJ often represents it as "slices" as well;
//   this will still apply across the current slice dimension.
// - If you later want per-channel-only / per-time-only behavior, tell me your exact use-case.
// ------------------------------------------------------------
function burnScaleBarOnAllSlices(widthUm, heightPx, thicknessPx, fontPx, locationStr) {

    n = nSlices();
    if (n < 1) n = 1;

    // Draw on each slice
    for (s = 1; s <= n; s++) {
        setSlice(s);

        run("Scale Bar...",
            "width=" + widthUm +
            " height=" + heightPx +
            " thickness=" + thicknessPx +
            " font=" + fontPx +
            " location=" + locationStr +
            " decimal=0"
        );
    }
}


// -------------------------
// Checkbox-style Yes/No
// -------------------------
function confirmYesNo(msg) {
    Dialog.create("Confirm");
    Dialog.addMessage(msg);
    Dialog.addCheckbox("Yes", true);
    Dialog.show();
    return Dialog.getCheckbox();
}

function stripExtension(filename) {
    dot = lastIndexOf(filename, ".");
    if (dot == -1) return filename;
    return substring(filename, 0, dot);
}

function closeAllImages() {
    while (nImages > 0) { selectImage(nImages); close(); }
}

// Close any image window that is NOT the keepTitle
function closeOtherThan(keepTitle) {
    n = nImages;
    while (n > 0) {
        selectImage(n);
        t = getTitle();
        if (t != keepTitle) close();
        n = n - 1;
    }
}