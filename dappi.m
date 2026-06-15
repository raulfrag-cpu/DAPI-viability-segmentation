% ==========================================================
% SCRIPT: SEPARACIÓN QUIRÚRGICA POR GRADIENTE DE INTENSIDAD
% ==========================================================

[files, path] = uigetfile({'.jpg;.png;*.tif'}, 'Selecciona las imágenes', 'MultiSelect', 'on');
if isequal(files,0), return; end
if ischar(files), files = {files}; end 

% --- PARÁMETROS DE CORTE DINÁMICO ---
% Si no separa, BAJA este valor (ej. 1.5). Si separa una célula en dos, SUBELO.
SENSIBILIDAD_CONTRASTE = 2.5; 

BRILLO_MIN_VIVA = 100;    
AREA_MIN_VIVA   = 5000;   % Bajado para no ignorar células pequeñas tras el corte
BRILLO_MIN_APOP = 35;     
AREA_MIN_APOP   = 2500;   
% ------------------------------------

for k = 1:length(files)
    img = imread(fullfile(path, files{k}));
    azul = img(:,:,3); 

    % 1. Maximizar contraste local para ver las "fronteras" entre células
    azul_adj = imadjust(azul); 
    azul_clahe = adapthisteq(azul_adj, 'ClipLimit', 0.02, 'Distribution', 'rayleigh');

    % 2. Suavizado muy ligero para no borrar la separación física
    suave = imgaussfilt(azul_clahe, 0.8);

    % 3. Máscara base
    bw = imbinarize(suave, 'adaptive', 'Sensitivity', 0.55);
    bw = bwareaopen(bw, 600); 

    % 4. --- MOTOR DE SEPARACIÓN POR PICOS DE LUZ ---
    % Buscamos los centros de cada célula basándonos en el brillo
    picos = imextendedmax(suave, SENSIBILIDAD_CONTRASTE);
    picos = bwmorph(picos, 'shrink', Inf); % Reduce cada pico a un solo punto (pixel)

    % 5. --- WATERSHED SOBRE EL GRADIENTE ---
    % Calculamos qué tan rápido cambia el brillo
    gradiente = imgradient(suave);

    % Forzamos que el corte pase por los valles del gradiente entre picos
    D_mod = imimposemin(gradiente, picos | ~bw);
    L = watershed(D_mod);

    % Aplicamos la separación a la máscara final
    bw_final = bw;
    bw_final(L == 0) = 0;
    bw_final = bwareaopen(bw_final, 800); % Limpieza de esquirlas

    stats = regionprops(bw_final, azul, 'Area', 'MeanIntensity', 'Centroid', 'EquivDiameter');

    vivas = 0;
    apop = 0;

    figure('Color', 'w', 'Units', 'normalized', 'Position', [0.1 0.3 0.8 0.4]);
    subplot(1,2,1); imshow(img); title('Original');
    subplot(1,2,2); imshow(img); hold on;

    for i = 1:length(stats)
        area = stats(i).Area;
        brillo = stats(i).MeanIntensity;
        centro = stats(i).Centroid;
        radio = stats(i).EquivDiameter / 2;

        if (brillo >= BRILLO_MIN_VIVA && area >= AREA_MIN_VIVA)
            viscircles(centro, radio, 'Color', 'g', 'LineWidth', 1.2);
            vivas = vivas + 1;
        elseif (brillo >= BRILLO_MIN_APOP && area >= AREA_MIN_APOP)
            viscircles(centro, radio, 'Color', 'r', 'LineWidth', 1.2);
            apop = apop + 1;
        end
    end
    title(['Vivas: ', num2str(vivas), ' | Apop: ', num2str(apop)]);
    hold off;
end