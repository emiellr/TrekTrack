/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  const receipts = app.findCollectionByNameOrId("receipts");
  receipts.fields.add(
    new FileField({
      name: "photo",
      maxSelect: 1,
      maxSize: 10485760,
      mimeTypes: [
        "image/jpeg",
        "image/png",
        "image/webp",
        "image/heic",
        "image/heif",
      ],
    })
  );
  app.save(receipts);
}, (app) => {
  const receipts = app.findCollectionByNameOrId("receipts");
  receipts.fields.removeByName("photo");
  app.save(receipts);
});
