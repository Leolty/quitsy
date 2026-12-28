#if QUITSY_TEST
import AppKit
struct Measurement {
    var value=rusage_info_v6()
    var time=mach_absolute_time()
    init(){
        let result=withUnsafeMutablePointer(to:&value){ p in
            p.withMemoryRebound(to:rusage_info_t?.self,capacity:1){proc_pid_rusage(getpid(),RUSAGE_INFO_V6,$0)}
        }
        precondition(result==0)
    }
    func report(_ label:String,from start:Measurement){
        var info=mach_timebase_info_data_t()
        mach_timebase_info(&info)
        let d=Double(time-start.time)
        let sec=d*Double(info.numer)/Double(info.denom)*1e-9
        let cpu=Double((value.ri_user_time+value.ri_system_time)-(start.value.ri_user_time+start.value.ri_system_time))*100/d
        let energy=Double(value.ri_energy_nj-start.value.ri_energy_nj)*1e-9
        let helper=ProcessSample.children(getpid())
        print(label,String(format:"%.2fs %.2f MB physical %.2f MB resident %.4f%% core %.5f J %.3f mW",sec,Double(value.ri_phys_footprint)/1e6,Double(value.ri_resident_size)/1e6,cpu,energy,energy*1000/sec),"children",helper.count)
        fflush(stdout)
    }
}
#endif
