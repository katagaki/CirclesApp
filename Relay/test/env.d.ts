declare namespace Cloudflare {
  interface Env extends import("../src/push").PushEnv {
    IMAGES: R2Bucket;
    IDENTITY: DurableObjectNamespace<import("../src/identity").Identity>;
    DROP: DurableObjectNamespace<import("../src/drop").Drop>;
    GALLERY: DurableObjectNamespace<import("../src/galleryStore").Gallery>;
    ROOM: DurableObjectNamespace<import("../src/room").Room>;
  }
}
